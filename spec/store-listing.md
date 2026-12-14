# 스토어 설명 초안 (내명함만들기)

> 상태: **초안**. 스토어 등록·심사 제출은 하지 않았다(종봉님 승인 전).
> 문구 규칙: 과장·보장 표현을 쓰지 않는다. 아직 확인하지 못한 기능(네이버 메일 서명, 인쇄 결과, iOS)은 약속하지 않는다.
> 예시 인물·회사는 모두 가상이다(`홍길동`, `(주)예시테크`, `샘플 스튜디오`).

## 앱 이름

**내명함만들기**

## 짧은 소개 (80자 이내)

> 역할마다 명함을 쉽게 만드는 앱. 메일 서명, QR·연락처 파일, 인쇄용 PNG·PDF까지.

## 전체 설명 (4,000자 이내)

```
내명함만들기 — 내 명함을 만드는 앱

역할마다 명함을 쉽게 만드는 앱입니다. dual은 "또 다른 나"라는 뜻입니다.

회사에서 쓰는 명함과 개인으로 쓰는 명함, 여러 역할의 명함을 각각 만듭니다. 이름·소속·직함·연락처·한 줄 소개를 넣고 디자인을 고르면 명함 한 장이 만들어집니다. 같은 사람의 명함이라도 역할이 다르면 따로 만들어 둘 수 있습니다.

만든 명함은 세 가지 방법으로 건넵니다.
· 메일 서명 — QR이 들어간 서명을 한 번 복사해 메일 서명 칸에 붙여넣습니다.
· 링크와 QR — 웹 명함 링크를 보내거나 QR로 보여 줍니다. 받는 사람은 앱을 설치하지 않아도 됩니다.
· 연락처 파일 — .vcf 파일로 보내 주소록에 저장합니다.

인쇄가 필요하면 PNG와 PDF로 저장합니다. PNG는 1075×650px이고, PDF는 앞·뒤 두 페이지 97×61mm입니다. 인쇄할 때는 이 파일을 인쇄소에 주세요. 실제 색과 재단 결과는 인쇄소에 확인하세요.

디자인은 8가지 중에서 고르고, 강조색 두 개와 정렬을 바꿀 수 있습니다. 고른 디자인은 목록 카드에도, 공유한 웹 명함에도 같은 값으로 보입니다.

저장은 이 기기 안에서만 합니다. 프로필은 브라우저 저장소나 앱 저장소에 남고 서버로 보내지 않습니다. 웹 명함 정보는 링크 안에만 담깁니다.

알아 두실 점
· 링크를 받은 사람은 그 링크를 계속 볼 수 있습니다. 링크를 회수하는 기능은 없습니다.
· 전화번호가 바뀌면 새 링크를 만들어 다시 공유해야 합니다. 옛 링크는 옛 정보를 보여 줍니다.
· 한글 글꼴은 기기에 있는 글꼴을 씁니다. 기기에 따라 모양이 조금 다를 수 있습니다.
· 만든 파일은 기기의 다운로드 폴더에 저장되고, 공유 시트로 메일·메시지 앱에 보낼 수 있습니다.

이 앱은 명함을 모아 두는 관리 앱이 아니라, 내 명함을 만드는 앱입니다.
```

## 영문 (선택, 짧은 버전)

```
My Business Card — make a card for each role

A simple app for making your own business cards. "Dual" means "another me": keep a card for your company role and another for your personal work, each with its own details and design.

Share a card as an email signature with a QR code, as a web card link, or as a .vcf contact file. The person who receives it does not need this app.

Save a print file as PNG (1075×650px) or as a two-page PDF (97×61mm, front and back). Ask your print shop about actual colors and trimming.

Your details stay on your device. Nothing is uploaded to a server.
```

## 스크린샷 문구 후보

1. **역할마다 명함 하나** — 회사 명함과 개인 명함을 따로 만듭니다.
2. **메일 서명에 QR까지** — 한 번 복사해 서명 칸에 붙여넣습니다.
3. **앱 없는 상대에게** — 링크와 QR, 연락처 파일로 보냅니다.
4. **인쇄용 파일로 저장** — 1075×650 PNG, 97×61mm 두 페이지 PDF.

## 확인하지 못한 것 (등록 전에 확인)

- 네이버 메일 서명 칸에 붙여넣은 결과. 지금은 Gmail·Outlook용 서식 복사와 HTML 코드 복사만 안내한다.
- 실제 인쇄물의 색과 재단 결과. 화면·파일 규격까지만 확인했다.
- iOS 동작. 앱은 안드로이드만 있다.
- 실기기에서의 저장·공유 시트 동작(안드로이드 SDK·기기가 없는 환경에서 작성).

## 근거 문구

- 웹 첫 화면: [`docs/index.html`](../docs/index.html) 머리말(제목·소개·목록).
- 기능 범위와 톤: [`spec/signature-spec.md`](signature-spec.md), [`spec/webcard-spec.md`](webcard-spec.md), [`spec/design-spec.md`](design-spec.md).
- 인쇄 안내 문구는 웹·앱 화면과 같은 문장을 쓴다.
