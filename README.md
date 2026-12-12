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

## 상태

- applicationId `app.dualcard` — 확정(2026-12-12). Play 등록 전이므로 변경 가능한 마지막 시점이었다.
- 웹카드 주소 `https://jjoljjol.github.io/dualcard/c.html` — 확정(종봉님).
- 제품명(정식 명칭)은 미확정.

## 금지

비밀값(키스토어·`key.properties`·서비스 계정·`.env`), 2급 비밀(`google-services.json`·광고 ID·anon 키) 커밋 금지. 샘플은 가상 인물·가상 도메인만(`홍길동` / `example.com`).
