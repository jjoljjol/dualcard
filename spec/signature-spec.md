# DualCard 이메일 서명 스펙 (Track A)

> 정적 웹앱 `docs/index.html`이 생성하는 이메일 서명 HTML의 규칙이다.
> 근거: 허브 이슈 #18에 게시된 Muse 기본설계 리뷰. 이 문서는 그 리뷰의 서명 관련 결정(①②와 인라인 테이블 규칙)을 구현 기준으로 고정한 것이다.

## 1. 바이트 예산 — 4,500바이트 이하

- 생성된 서명 HTML 전체(Outlook 조건부 주석 포함)는 **UTF-8 기준 4,500바이트 이하**여야 한다.
  - 네이버 메일 서명 제한이 약 5,000바이트로 알려져 있어(실계정 검증 필요), 여유를 둔 상한이다.
  - 최초 설계안의 20KB 예산은 이 제한에 걸리므로 폐기한다.
- 생성기는 바이트 수를 **실시간으로 표시**하고, 예산 초과 시 경고 문구와 줄이는 방법(소개 축소, 로고·SNS 제외)을 함께 보여준다.
- QR 이미지도 이 예산에 포함된다(약 300바이트). 샘플 서명은 **2,888바이트**다.
- 바이트 수는 `TextEncoder`로 인코딩한 실제 UTF-8 바이트 수로 센다. 한글은 1자 = 3바이트이므로 문자 수로 세면 안 된다.

## 2. 복사 버튼 2개 — 붙여넣는 곳이 다르다

| 버튼 | 클립보드 내용 | 쓰는 곳 |
|---|---|---|
| **서식 복사 (Gmail·Outlook)** | `text/html`(서명 HTML) + `text/plain`(텍스트 서명) 동시 기록 | Gmail·Outlook 서명 설정 칸에 그대로 붙여넣기 |
| **HTML 코드 복사 (네이버)** | HTML 소스 텍스트 | 네이버 메일 서명 HTML 편집 모드에 소스 붙여넣기 |

- 서식 복사는 `ClipboardItem`으로 두 형식을 한 번에 기록한다. 받는 쪽이 HTML을 못 받으면 텍스트 서명으로 떨어진다.
- `ClipboardItem`이 막힌 브라우저에서는 미리보기 영역을 선택해 `execCommand('copy')`로 서식 복사를 시도하고, 그것도 실패하면 사용자에게 직접 선택 복사를 안내한다.
- 텍스트 서명(`text/plain`)은 이름 / 직함·소속 / 소개 / 연락처 한 줄 순서로, HTML과 같은 정보를 담는다.

### 2-1. 한 번의 복사 — 저장하면 QR 든 서명이 클립보드로

- 명함을 저장하면 **한 번의 복사**로 QR이 든 완성 서명이 클립보드에 들어간다. 사용자가 QR을 따로 저장하거나 이미지를 합성하지 않는다.
  - 웹: 편집기 서명 칸의 「서식 복사 (Gmail·Outlook)」가 그 버튼이다. 입력은 자동 저장되므로 별도 저장 버튼을 누르지 않아도 된다.
  - 앱: 편집 화면 「저장하고 메일 서명 복사 (QR 포함)」, 명함 목록 메뉴 「메일 서명 복사 (QR 포함)」, 공유 화면 서명 탭 「메일 서명 복사 (QR 포함)」.
- 앱의 복사는 서식(HTML+텍스트)을 함께 넣는다. Android 네이티브 `ClipData.newHtmlText`(채널 `app.dualcard/clipboard`)를 쓰고, 채널이 없거나 실패하면 서명 HTML 코드를 넣은 뒤 그 사실을 화면에 알린다(`app/lib/core/clipboard_signature.dart`).
- 실패·미지원 경로를 조용히 넘기지 않는다. 클립보드 실패, 서식 복사 불가, 이미지 차단은 각각 한 줄로 알린다.

## 3. 마크업 규칙 — 인라인 스타일 `<table>`만

- 레이아웃은 `<table role="presentation" cellpadding="0" cellspacing="0" border="0">` 하나로만 만든다.
- **금지**: 외부 CSS, `<style>` 블록, flex, grid, 웹폰트, `class` 기반 스타일. 스타일은 전부 인라인 `style` 속성으로 쓴다.
- 폰트는 시스템 폰트만: `Arial, 'Malgun Gothic', 'Apple SD Gothic Neo', sans-serif`.
- 테이블에 `border-collapse:collapse`와 `mso-table-lspace:0pt; mso-table-rspace:0pt`를 넣어 Outlook의 셀 간격 벌어짐을 막는다.
- **Outlook 조건부 주석**으로 본문을 감싸 폭(680px)과 폰트를 고정한다. QR 칸까지 들어가므로 520px에서 넓혔다.

  ```html
  <!--[if mso]><table role="presentation" width="680" cellpadding="0" cellspacing="0" border="0"><tr><td style="font-family:...;"><![endif]-->
  ... 서명 테이블 ...
  <!--[if mso]></td></tr></table><![endif]-->
  ```

- 모든 사용자 입력은 HTML 이스케이프한 뒤 넣는다. URL은 `http(s)://`만 허용하고, 그 외 스킴(`javascript:` 등)은 버린다.
- 연락처 링크: 이메일 `mailto:`, 전화 `tel:`(숫자와 `+`만), 웹사이트·SNS는 `https://` 링크. 링크 색은 인라인으로 고정하고 밑줄을 없앤다.

## 4. 이미지 규칙

- 로고는 **공개 고정 URL**의 `<img>`로만 넣는다. **data URI 금지**(메일 클라이언트가 막고, 바이트 예산도 폭증한다).
- `<img>`에는 `width`·`height`·`alt`를 반드시 쓴다. 권장 원본 120×40px, 표시 크기도 120×40으로 고정해 레이아웃이 흔들리지 않게 한다.
- 이미지가 차단·실패해도 **이름·소속·연락처는 항상 텍스트로 존재**해야 한다. 정보를 이미지에만 담지 않는다.

## 4-1. 웹 명함 QR — 서명 오른쪽에 붙는다

- 서명 오른쪽 칸에 QR 이미지를 넣는다. 크기는 **112×112 표시**, 원본 **224×224**, 오류정정 **M**, 여백 **1**.
- QR 주소는 `https://api.qrserver.com/v1/create-qr-code/?size=224x224&ecc=M&qzone=1&data=<웹카드 URL 인코딩>`.
- QR 이미지를 **웹카드 링크 `<a>`로 감싼다**. 메일이 원격 이미지를 막아도 이름·연락처·링크는 남는다.
- QR을 만들면 웹카드 URL(프로필 포함)이 api.qrserver.com 으로 전송된다. 이 사실을 화면 안내에 적는다.
- 색: 강조선(3px)과 연락처 링크가 명함의 **회사 대표색**을 따른다. 값이 없으면 `#2f6bff`.
- 값의 정본은 `docs/card-identity.json` 이다. `spec/card-design-spec.md` §1.

## 4-2. 웹과 앱이 같은 서명 한 벌을 쓴다

- 웹 빌더 `docs/index.html`의 `buildSignature` 와 앱 `app/lib/core/signature_builder.dart`의 `buildSignatureHtml` 은 **같은 문자열**을 만든다.
- 골든 파일: `spec/fixtures/signature-sample.html` (샘플 `spec/fixtures/signature-sample.json`).
  - 생성: `node scripts/card-identity.mjs` (웹 빌더로 만든다)
  - 비교: `app/test/card_identity_test.dart` (`flutter test`)
- 값이 한쪽만 바뀌면 골든 테스트가 실패한다. 서명을 고칠 때는 ① 웹 빌더 수정 → ② `node scripts/card-identity.mjs` → ③ 앱 빌더를 같은 문자열로 수정 → ④ `flutter test`.

## 5. 프로필 필드와 표시 순서

이름(필수) · 영문이름(선택) · 소속 · 직함 · 이메일 · 전화 · 웹사이트 · 한 줄 소개 · SNS 링크(선택) · 로고 URL(선택)

표시 순서: (로고) | 이름 + 영문이름 → 직함 · 소속 → 한 줄 소개 → 이메일 | 전화 | 웹사이트 | SNS.
빈 필드는 줄 자체를 만들지 않는다.

## 6. 완료 기준

- [ ] 샘플 프로필(가상 인물) 서명 HTML이 4,500바이트 이하이고, 생성기가 바이트 수와 초과 경고를 실시간 표시한다.
- [ ] 「서식 복사」가 `text/html` + `text/plain`을 동시 기록하고, Gmail·Outlook 서명 칸에 붙여넣으면 표 레이아웃이 유지된다.
- [ ] 「HTML 코드 복사」한 소스를 네이버 메일 HTML 편집 모드에 붙여넣으면 같은 모양으로 보인다. (실계정 검증 필요 — 네이버 제한 약 5,000바이트는 알려진 값)
- [ ] 서명 HTML에 `<style>`, flex, grid, 웹폰트, data URI가 없다. 인라인 스타일 테이블 + Outlook 조건부 주석만 있다.
- [ ] 로고 이미지가 차단된 상태에서도 이름·연락처 텍스트만으로 명함이 성립한다.
- [ ] 명함을 저장한 뒤 **한 번의 복사**로 QR이 든 완성 서명이 클립보드에 들어간다(웹·앱).
- [ ] 붙여넣은 서명에서 QR 이미지가 보이고, 감싼 링크를 누르면 웹 명함이 열린다.
- [ ] 서식 복사가 막힌 기기에서는 HTML 코드로 대신 넣고, 그 사실을 화면에 알린다.
- [ ] 레포가 Public이므로 샘플 데이터는 가상 인물만 쓴다. 실명·실연락처 금지.
