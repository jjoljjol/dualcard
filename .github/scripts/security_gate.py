#!/usr/bin/env python3
"""보안 검사 게이트 — semgrep / osv-scanner 결과를 집계하고 기준선으로 판정한다.

표준출력은 Markdown 이고, 워크플로에서 `>> "$GITHUB_STEP_SUMMARY"` 로 잡 Summary 에 넣는다.
경고·오류 표시(`::warning::`)는 표준에러로 보낸다(로그에만 남고 Summary 를 깨지 않게).
외부 패키지 없이 표준 라이브러리만 쓴다.

사용법
  security_gate.py semgrep --input semgrep.json [--enforce] [--fail-on ERROR]
  security_gate.py osv --input osv-results.json --baseline .github/osv-baseline.txt [--enforce]

종료 코드
  0 = 통과(또는 미강제), 1 = 게이트 실패, 2 = 입력 오류
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

# OSV(GHSA) 심각도 순서. CVSS 점수는 아래 구간으로 옮긴다.
SEV_ORDER = ["CRITICAL", "HIGH", "MODERATE", "LOW", "UNKNOWN"]
GATE_SEVERITIES = {"CRITICAL", "HIGH"}

# semgrep CE 는 INFO/WARNING/ERROR 를 쓰고, Pro 룰은 CRITICAL~LOW 를 쓴다. 3단으로 접는다.
SEMGREP_BUCKETS = ["ERROR", "WARNING", "INFO", "OTHER"]
SEMGREP_MAP = {
    "CRITICAL": "ERROR",
    "HIGH": "ERROR",
    "ERROR": "ERROR",
    "MEDIUM": "WARNING",
    "MODERATE": "WARNING",
    "WARNING": "WARNING",
    "LOW": "INFO",
    "INFO": "INFO",
}


def warn(message: str) -> None:
    print(f"::warning::{message}", file=sys.stderr)


def error(message: str) -> None:
    print(f"::error::{message}", file=sys.stderr)


def load_json(path: str) -> dict:
    p = Path(path)
    if not p.is_file():
        error(f"결과 파일이 없습니다: {path}")
        raise SystemExit(2)
    try:
        return json.loads(p.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        error(f"결과 파일을 JSON 으로 읽지 못했습니다: {path} ({exc})")
        raise SystemExit(2)


def clamp_text(text: str, limit: int = 90) -> str:
    text = " ".join((text or "").split())
    return text if len(text) <= limit else text[: limit - 1] + "…"


# --------------------------------------------------------------------------- semgrep


def semgrep_bucket(raw: str) -> str:
    return SEMGREP_MAP.get((raw or "").strip().upper(), "OTHER")


def collect_semgrep(data: dict) -> list[dict]:
    findings = []
    for item in data.get("results") or []:
        extra = item.get("extra") or {}
        findings.append(
            {
                "rule": item.get("check_id") or "?",
                "path": item.get("path") or "?",
                "line": (item.get("start") or {}).get("line") or 0,
                "severity": semgrep_bucket(extra.get("severity")),
                "message": clamp_text(extra.get("message") or ""),
            }
        )
    return findings


def run_semgrep(args) -> int:
    data = load_json(args.input)
    findings = collect_semgrep(data)

    counts = {bucket: 0 for bucket in SEMGREP_BUCKETS}
    for finding in findings:
        counts[finding["severity"]] += 1
    errors = data.get("errors") or []

    print("### semgrep CE (`p/default`)\n")
    print("| 심각도 | 건수 |")
    print("| --- | ---: |")
    for bucket in SEMGREP_BUCKETS:
        if bucket == "OTHER" and counts[bucket] == 0:
            continue
        print(f"| {bucket} | {counts[bucket]} |")
    print(f"| **합계** | **{len(findings)}** |")
    print()

    if errors:
        print(f"스캔 중 오류 {len(errors)}건(일부 파일·룰 건너뜀). 상세는 잡 로그 참고.\n")

    if findings:
        print("<details><summary>지적 목록 (최대 20건)</summary>\n")
        print("| 심각도 | 규칙 | 위치 | 내용 |")
        print("| --- | --- | --- | --- |")
        for finding in findings[:20]:
            print(
                f"| {finding['severity']} | `{finding['rule']}` | "
                f"`{finding['path']}:{finding['line']}` | {finding['message']} |"
            )
        if len(findings) > 20:
            print(f"\n…외 {len(findings) - 20}건")
        print("\n</details>\n")

    tripping = sum(
        1
        for finding in findings
        if SEMGREP_BUCKETS.index(finding["severity"]) <= SEMGREP_BUCKETS.index(args.fail_on)
    )

    if not args.enforce:
        print(f"게이트: **미강제** — 실패시키지 않습니다. ({args.fail_on} 이상 {tripping}건)")
        return 0

    if tripping:
        error(f"semgrep: {args.fail_on} 이상 {tripping}건 — 게이트 실패")
        print(f"게이트: **실패** — {args.fail_on} 이상 {tripping}건")
        return 1

    print(f"게이트: **통과** — {args.fail_on} 이상 0건")
    return 0


# --------------------------------------------------------------------------- osv-scanner


def cvss_v3_score(vector: str) -> float | None:
    """CVSS v3.x 기본 점수(베이스 스코어)를 계산한다. 벡터가 아니면 None."""
    if not vector.upper().startswith("CVSS:3"):
        return None
    try:
        parts = dict(
            piece.split(":", 1) for piece in vector.split("/")[1:] if ":" in piece
        )
        scope = parts["S"].upper()
        av = {"N": 0.85, "A": 0.62, "L": 0.55, "P": 0.2}[parts["AV"].upper()]
        ac = {"L": 0.77, "H": 0.44}[parts["AC"].upper()]
        ui = {"N": 0.85, "R": 0.62}[parts["UI"].upper()]
        if scope == "C":
            pr = {"N": 0.85, "L": 0.68, "H": 0.5}[parts["PR"].upper()]
        else:
            pr = {"N": 0.85, "L": 0.62, "H": 0.27}[parts["PR"].upper()]
        weights = {"H": 0.56, "L": 0.22, "N": 0.0}
        conf, integ, avail = (
            weights[parts["C"].upper()],
            weights[parts["I"].upper()],
            weights[parts["A"].upper()],
        )
    except (KeyError, IndexError, AttributeError):
        return None

    iss = 1 - (1 - conf) * (1 - integ) * (1 - avail)
    impact = 7.52 * (iss - 0.029) - 3.25 * (iss - 0.02) ** 15 if scope == "C" else 6.42 * iss
    if impact <= 0:
        return 0.0
    exploitability = 8.22 * av * ac * pr * ui
    base = (
        min(1.08 * (impact + exploitability), 10)
        if scope == "C"
        else min(impact + exploitability, 10)
    )
    return math.ceil(base * 10) / 10


def bucket_from_score(score: float | None) -> str:
    if score is None:
        return "UNKNOWN"
    if score >= 9.0:
        return "CRITICAL"
    if score >= 7.0:
        return "HIGH"
    if score >= 4.0:
        return "MODERATE"
    if score > 0.0:
        return "LOW"
    return "UNKNOWN"


def osv_severity(vuln: dict) -> str:
    """GHSA 심각도 → CVSS 점수 순으로 본다. 둘 다 없으면 UNKNOWN(경고만)."""
    raw = (vuln.get("database_specific") or {}).get("severity")
    if isinstance(raw, str):
        name = raw.strip().upper()
        if name == "MEDIUM":
            name = "MODERATE"
        if name in SEV_ORDER:
            return name

    best: float | None = None
    for entry in vuln.get("severity") or []:
        kind = (entry.get("type") or "").upper()
        score = (entry.get("score") or "").strip()
        value: float | None
        if score.upper().startswith("CVSS:2"):
            value = None
        elif score.upper().startswith("CVSS:3") or kind.startswith("CVSS_V3"):
            value = cvss_v3_score(score)
        else:
            try:
                value = float(score)
            except ValueError:
                value = None
        if value is not None and (best is None or value > best):
            best = value
    return bucket_from_score(best)


def collect_osv(data: dict) -> list[dict]:
    findings: list[dict] = []
    seen: set[tuple[str, str, str]] = set()
    for result in data.get("results") or []:
        source = (result.get("source") or {}).get("path") or ""
        for pkg in result.get("packages") or []:
            meta = pkg.get("package") or {}
            name = meta.get("name") or "?"
            version = meta.get("version") or "?"
            for vuln in pkg.get("vulnerabilities") or []:
                ident = vuln.get("id") or "?"
                key = (ident, name, version)
                if key in seen:
                    continue
                seen.add(key)
                findings.append(
                    {
                        "id": ident,
                        "aliases": [a for a in (vuln.get("aliases") or []) if a],
                        "package": name,
                        "version": version,
                        "source": source,
                        "severity": osv_severity(vuln),
                        "summary": clamp_text(vuln.get("summary") or "", 70),
                    }
                )
    return findings


def load_baseline(path: str) -> list[tuple[str, str | None]]:
    p = Path(path)
    if not p.is_file():
        warn(f"기준선 파일이 없습니다: {path} (기준선 없이 판정)")
        return []
    entries: list[tuple[str, str | None]] = []
    for raw in p.read_text(encoding="utf-8").splitlines():
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        parts = line.split()
        entries.append((parts[0], parts[1] if len(parts) > 1 else None))
    return entries


def in_baseline(finding: dict, entries: list[tuple[str, str | None]]) -> bool:
    for ident, package in entries:
        if package is not None and package != finding["package"]:
            continue
        if ident == finding["id"] or ident in finding["aliases"]:
            return True
    return False


def run_osv(args) -> int:
    data = load_json(args.input)
    findings = collect_osv(data)
    baseline = load_baseline(args.baseline)
    # 취약점이 0건이면 osv-scanner JSON 의 results 가 비어 경로를 알 수 없다. --target 으로 받는다.
    lockfiles = sorted(
        {
            (result.get("source") or {}).get("path") or "?"
            for result in data.get("results") or []
        }
        - {"?"}
    ) or ([args.target] if args.target else [])

    counts = {sev: 0 for sev in SEV_ORDER}
    known = {sev: 0 for sev in SEV_ORDER}
    fresh = {sev: 0 for sev in SEV_ORDER}
    for finding in findings:
        counts[finding["severity"]] += 1
        if in_baseline(finding, baseline):
            known[finding["severity"]] += 1
        else:
            fresh[finding["severity"]] += 1

    target = ", ".join(f"`{path}`" for path in lockfiles) if lockfiles else "대상 없음"
    print(f"### osv-scanner ({target})\n")
    if not findings:
        print("취약점 0건 — 스캔한 lockfile 의 모든 패키지가 알려진 취약점 없음.\n")
    else:
        print("| 심각도 | 건수 | 기준선 | 신규 |")
        print("| --- | ---: | ---: | ---: |")
        for sev in SEV_ORDER:
            if sev == "UNKNOWN" and counts[sev] == 0:
                continue
            print(f"| {sev} | {counts[sev]} | {known[sev]} | {fresh[sev]} |")
        print(f"| **합계** | **{len(findings)}** | **{sum(known.values())}** | **{sum(fresh.values())}** |")
        print()
        print("| 심각도 | 취약점 | 패키지 | 내용 |")
        print("| --- | --- | --- | --- |")
        for finding in findings:
            mark = " (기준선)" if in_baseline(finding, baseline) else ""
            print(
                f"| {finding['severity']} | [{finding['id']}](https://osv.dev/vulnerability/"
                f"{finding['id']}){mark} | `{finding['package']}@{finding['version']}` | "
                f"{finding['summary']} |"
            )
        print()

    for finding in findings:
        if finding["severity"] in GATE_SEVERITIES or in_baseline(finding, baseline):
            continue
        warn(
            f"osv-scanner: {finding['id']} ({finding['severity']}) — "
            f"{finding['package']}@{finding['version']} · 경고만, 게이트 통과"
        )

    gate_hits = [
        finding
        for finding in findings
        if finding["severity"] in GATE_SEVERITIES and not in_baseline(finding, baseline)
    ]

    if not gate_hits:
        print(
            "게이트: **통과** — high·critical 기준선 초과 0건"
            + (f" (기준선 {sum(known.values())}건 제외)" if known else "")
        )
        return 0

    for finding in gate_hits:
        error(
            f"osv-scanner: {finding['id']} ({finding['severity']}) "
            f"{finding['package']}@{finding['version']} — 신규 high·critical"
        )

    if not args.enforce:
        print(f"게이트: **미강제** — 신규 high·critical {len(gate_hits)}건 (실패시키지 않음)")
        return 0

    print(f"게이트: **실패** — 신규 high·critical {len(gate_hits)}건")
    return 1


# --------------------------------------------------------------------------- main


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="semgrep·osv-scanner 결과 집계/게이트")
    sub = parser.add_subparsers(dest="command", required=True)

    semgrep = sub.add_parser("semgrep", help="semgrep JSON 을 심각도별로 집계")
    semgrep.add_argument("--input", required=True, help="semgrep --json 결과 파일")
    semgrep.add_argument(
        "--fail-on",
        default="ERROR",
        choices=SEMGREP_BUCKETS[:3],
        help="이 심각도 이상이면 실패 (기본 ERROR)",
    )
    semgrep.add_argument("--enforce", action="store_true", help="게이트를 강제한다")

    osv = sub.add_parser("osv", help="osv-scanner JSON 을 기준선과 비교")
    osv.add_argument("--input", required=True, help="osv-scanner --format json 결과 파일")
    osv.add_argument(
        "--baseline", default=".github/osv-baseline.txt", help="기준선 파일 경로"
    )
    osv.add_argument(
        "--target", default="", help="검사한 lockfile 경로(취약점 0건일 때 표시용)"
    )
    osv.add_argument("--enforce", action="store_true", help="게이트를 강제한다")

    args = parser.parse_args(argv)
    return run_semgrep(args) if args.command == "semgrep" else run_osv(args)


if __name__ == "__main__":
    raise SystemExit(main())
