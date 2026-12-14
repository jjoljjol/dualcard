# DualCard (가칭)

내 명함 두 개(본캐·부캐)를 한 번 만들면, **메일 서명으로 붙고** · **링크·QR·연락처 파일로 상대 앱 없이 전달된다.**

정본 설계: [jjoljjol-agent-cowork#18](https://github.com/jjoljjol/jjoljjol-agent-cowork/issues/18)

## 2-트랙 구조

| 트랙 | 위치 | 내용 | 소유 |
|---|---|---|---|
| A · PC 웹앱 | `docs/` (GitHub Pages 사이트 루트) | 멀티 프로필 편집 · 이메일 서명 생성 + 원클릭 복사 · 공개 웹 명함 카드(PNG/PDF) | Muse |
| B · Android 앱 | `app/` | QR 표시 · `.vcf` 공유 시트 · (2단계) NFC 태그 | Buffy / Freebuff |

- 설계·호환성 스펙 문서: `spec/`
- 사이트 배포: `main` / `/docs` (Pages legacy, `docs/.nojekyll` 유지 — 머지가 곧 배포)
- 공통 데이터는 프로필 JSON(본캐·부캐 N개). v0 동기화는 JSON 수동 내보내기/가져오기, 서버·계정 없음.

## 하지 않는 것

- 타인 명함 스캔·OCR·보관함
- 명함장(주소록) 대체, CRM 연동
- 상대방 연락처 수집·업로드 (전달은 내 명함을 주는 방향만)

## 명함 디자인 (회사 CI)

- 명함은 **실제 비율 91 × 55mm**로 그린다. 앞면은 회사 CI(마크·소속·대표색), 뒷면은 웹 명함 QR이다.
- 편집기(`docs/index.html`)는 저장된 명함을 **명함 컬렉션**으로 보여 준다. 카드를 누르면 그 명함을 편집하고, 「뒤면 (QR)」으로 QR을 본다.
- 공개 웹 명함(`docs/c.html`)도 같은 카드 디자인으로 앞·뒤를 보여 준다. 모양은 `docs/card.css`·`docs/card-render.js` 한 벌을 같이 쓴다.
- 디자인 값의 정본은 `docs/card-identity.json` 이다. 앱은 `app/lib/core/card_identity.dart` 로 같은 값을 쓴다. 스펙: `spec/card-design-spec.md`
- 서명에는 웹 명함 QR이 들어가고, **웹과 앱이 같은 문자열**을 만든다(골든 `spec/fixtures/signature-sample.html`).

## 상태

- applicationId `app.dualcard` — 확정(2026-12-12). Play 등록 전이므로 변경 가능한 마지막 시점이었다.
- 웹카드 주소 `https://jjoljjol.github.io/dualcard/c.html` — 확정(종봉님). 편집기·앱·서명 QR이 모두 이 주소를 쓴다.
- 명함 디자인·서명 값 — `docs/card-identity.json` 정본(2026-12-14).
- 제품명(정식 명칭)은 미확정.

## 금지

비밀값(키스토어·`key.properties`·서비스 계정·`.env`), 2급 비밀(`google-services.json`·광고 ID·anon 키) 커밋 금지. 샘플은 가상 인물·가상 도메인만(`홍길동` / `example.com`).

## 보안 검사 게이트

CI에서 도는 검사 목록. 모두 `.github/workflows/` 에 있다.

| 검사 | 워크플로 | 무엇을 보나 | 지금 정책 |
|---|---|---|---|
| 비밀값 | `gitleaks.yml` | 커밋된 키·토큰(전체 히스토리) | 실패 시 머지 불가 |
| 정적 분석·테스트 | `flutter-ci.yml` | `app/` 의 `flutter analyze`·`flutter test` | 실패 시 머지 불가 |
| 코드 패턴 | `semgrep.yml` | `p/default` 룰셋(357개 룰) | **미강제** — 건수만 Summary 에 기록 |
| 의존성 취약점 | `osv-scanner.yml` | `app/pubspec.lock` (Dart/Pub) | high·critical **신규만** 실패, 나머지는 경고 |

### semgrep (`semgrep.yml`)

- `semgrep scan --config p/default` 하나만 쓴다. semgrep CE 라 계정·시크릿이 없다.
- 결과 JSON 을 `.github/scripts/security_gate.py` 로 심각도별(ERROR/WARNING/INFO) 집계해 잡 Summary 에 표로 남긴다.
- **지금은 실패시키지 않는다.** 초록으로 뜨는 것을 확인한 뒤 워크플로 env `SEMGREP_ENFORCE: "true"` 로 켠다. 기준 심각도는 `SEMGREP_FAIL_ON`(기본 `ERROR`).
- 오탐은 해당 줄에 `# nosemgrep: <규칙-id>` 주석으로만 처리한다. 레포 전체 예외 목록은 만들지 않는다.

### osv-scanner (`osv-scanner.yml`)

- 대상은 `app/pubspec.lock` 하나. osv-scanner v2 는 Dart 의 `pubspec.lock`·`package_config.json` 을 **직접** 읽는다 — SBOM 변환이 필요 없다.
- `pubspec.yaml` 이 아니라 잠금 파일을 본다. `^1.2.3` 은 범위라 실제 설치 버전을 알 수 없고, `pubspec.lock` 은 `flutter pub get` 이 고른 정확한 버전을 담는다.
- 판정: 기준선에 없는 **high·critical 만 실패**. moderate·low·unknown 은 `::warning::` 으로 남기고 통과.
- 주 1회(월 00:00 KST) 정기 실행한다. 코드가 그대로여도 새로 공개된 취약점은 잡아야 한다.
- 바이너리는 릴리스에서 받고 `osv-scanner_SHA256SUMS` 로 검증한다(액션 마켓 의존 없음).

### 기준선 (`.github/osv-baseline.txt`)

- 한 줄에 하나: `GHSA-ID` 또는 `GHSA-ID 패키지명`. CVE 별칭도 매칭된다. `#` 뒤는 주석.
- 먼저 패키지를 올려서 해결한다. 올릴 수 없을 때만 적고 이유를 주석으로 남긴다. 해결되면 그 줄을 지운다.
- 2026-12-12 현재 `app/pubspec.lock` 74개 패키지에서 high 이상 0건 → 등록 항목 없음.

### 첫 실행 결과 (2026-12-12, PR 시점)

- semgrep: ERROR 0 · WARNING 11 · INFO 0. WARNING 10건은 워크플로의 액션 태그(`actions/checkout@v4` 등) 가변 참조 지적, 1건은 `docs/index.html` 의 외부 스크립트 `integrity` 누락.
- osv-scanner: 취약점 0건(74개 패키지).

### APK 정적 분석 (MobSF) — 아직 없음

이 저장소 CI 에는 넣지 않았다. GitHub hosted 러너에서 MobSF 를 돌리려면 컨테이너 실행과 별도 구성이 필요하고, 릴리스 APK 는 키스토어가 있어야 만든다. 돌릴 때는 아래 두 방법 중 하나를 쓴다.

1. **로컬**: Antigravity 에서 `flutter build apk --release` 로 APK 를 만들고, 노트북에서 MobSF(`docker run -p 8000:8000 opensecurity/mobile-security-framework-mobsf`)에 업로드해 정적 분석 리포트를 받는다. 결과는 PR 본문에 요약만 붙이고 APK·리포트는 커밋하지 않는다.
2. **self-hosted 러너**: 레포 전용 러너에서 MobSF 컨테이너를 띄우고 `POST /api/v1/upload` + `POST /api/v1/scan` REST API 로 점수를 받아 Summary 에 남긴다. 키스토어는 러너의 시크릿/환경에만 둔다.

두 방법 모두 이번 PR 범위 밖이다. 지금은 gitleaks(비밀값) + semgrep(코드 패턴) + osv-scanner(의존성) 세 층으로 둔다.
