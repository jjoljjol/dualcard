# app — 내명함만들기 Android (Track B, v0)

> 표시 이름은 **내명함만들기**다(2026-12-14 종봉님 지시). applicationId(`app.dualcard`)·
> 패키지 경로·레포 이름·공유 링크(`docs/c.html`)는 그대로 둔다. 런처 이름은
> `android/app/src/main/res/values/strings.xml` 의 `app_name` 한 곳에서 관리한다.

Flutter 안드로이드 앱. 본캐·부캐 명함을 나눠 관리하고, **앱을 설치하지 않은 상대**에게
QR 링크와 이메일 서명 HTML로 명함을 전달한다.

- 스펙(정본): [`../spec/webcard-spec.md`](../spec/webcard-spec.md), [`../spec/signature-spec.md`](../spec/signature-spec.md), [`../spec/design-spec.md`](../spec/design-spec.md)
- 웹카드 페이지: `https://jjoljjol.github.io/dualcard/c.html#<압축 프로필>`
- 생성 명령: `flutter create --org app.dualcard --project-name dualcard --platforms android .`
  (생성 결과는 `app.dualcard.dualcard` 이고, applicationId·namespace를 `app.dualcard` 로 정리했다.)

## v0 기능

| 기능 | 위치 |
|---|---|
| 명함 여러 장 CRUD (이름·소속·직함·전화·이메일·링크·한 줄 소개) | `lib/ui/library_page.dart`, `lib/ui/edit_page.dart` |
| 목록 카드 미리보기 (91:55, 명함 모습 그대로, 로고 캐시) | `lib/ui/card_preview.dart`, `lib/ui/card_style.dart` |
| 디자인 만들기: 프리셋 8종 썸네일·강조색 2개·정렬·앞뒤 시안, 저장 | `lib/ui/design_page.dart`, `lib/core/design_preset.dart` |
| QR 링크 (`c.html#<압축 프로필>`, 300바이트 예산, 오류정정 M) | `lib/ui/share_page.dart`, `lib/core/profile_codec.dart` |
| 이메일 서명 HTML 복사 (4,500바이트 예산) + 텍스트 서명 | `lib/ui/share_page.dart`, `lib/core/signature_builder.dart` |
| 저장하고 한 번에 QR 포함 서명 복사 (서식 클립보드) | `lib/ui/edit_page.dart`, `lib/ui/library_page.dart`, `lib/core/clipboard_signature.dart` |
| 연락처 `.vcf` 파일 공유 시트(`share_plus`) + 텍스트 복사 (vCard 3.0 + CRLF + N 필드) | `lib/ui/share_page.dart`, `lib/core/vcard_builder.dart` |
| JSON 수동 내보내기/가져오기 (서버 동기화 없음) | `lib/ui/backup_page.dart`, `lib/core/backup.dart` |
| 회사 로고 이미지 (갤러리에서 고르면 긴 변 512px·200KB 이하로 줄여 보관) | `lib/ui/edit_page.dart`, `lib/core/logo_image.dart` |
| 기기 저장(localStorage와 같은 키·같은 모양) | `lib/data/profile_store.dart` |

## 회사 로고 이미지

- 고른 이미지는 JPEG로 다시 인코딩한다(투명 배경은 흰색). 긴 변 512px·200KB 이하가 되게
  품질을 낮춰 가며 줄인다(`prepareLogo`).
- 보관은 기존 백업·저장 JSON에 `logoImage`로 같이 들어간다. 외부 업로드 서버는 없다.
- 사진 로고는 **공유 웹카드 링크(프래그먼트·QR)에 넣지 않는다**. 원본 200KB를 넣으면
  base64로 약 27만 자가 되어 QR(최대 약 2.3KB)에 들어가지 않고, 받는 사람 화면에서 카드
  비율도 깨진다. 사진 로고는 이 기기의 명함 미리보기·관리에만 쓴다
  (`spec/card-design-spec.md` §6). 그래서 사진 로고를 넣어도 웹카드 링크 길이는 그대로다.
- 이메일 서명은 `logoUrl`(공개 주소)만 쓴다. 200KB 이미지 data URL은 4,500바이트 예산을
  넘고 메일 클라이언트가 지우기 때문이다.
- 로고가 없어도 명함·QR·서명은 그대로 동작한다.

## 목록 카드 미리보기

- 목록의 각 항목은 생성한 명함 모습을 그대로 줄인 카드다. 비율은 실제 명함과 같은 **91 × 55mm**이고,
  화면 폭에 맞춰 비례해 줄인다(`CardPreview` + `aspectRatio`).
- 디자인 값(색·글자 크기·로고 크기)은 `lib/ui/card_style.dart` 한 곳에 모았다. 공개 웹카드
  (`docs/c.html`)의 값을 그대로 옮겼으므로 새 디자인 체계가 아니다. 웹 목록도 같은 값을 쓴다.
- 저장된 명함에 **디자인 프리셋 값이 있으면** 그 배경·글자색·연락처 색·정렬·글꼴을 쓰고,
  없으면 `card_style.dart` 기본값을 쓴다(`DesignPresets.forProfile`). 프리셋 값은 웹과 같은
  파일(`assets/design_presets.json`, 정본 `docs/design-presets.json`)에서 읽는다.
- 디자인을 고르는 화면은 `lib/ui/design_page.dart` 다. 목록 카드 아래 「디자인 만들기」나 카드 메뉴에서 열린다.
  프리셋 8종 썸네일·강조색 2개·정렬·앞뒤 시안을 바로 바꾸고, 저장하면 프로필 JSON에 값이 들어간다.
- 디자인 화면에서 **PNG·PDF 저장과 공유**까지 한다(아래 「인쇄 파일 내보내기」).
- 로고는 기기 보관본(`logoImage`)을 쓰고(사진 로고는 링크에 넣지 않는다), 바이트를 `LogoBytesCache`(최대 32개)에 캐시한다.
  같은 바이트를 돌려주므로 Flutter 이미지 캐시가 다시 쓰이고, `cacheWidth` 로 디코딩 크기를 제한한다.
- 글이 넘치면 말줄임으로 자르되 이름은 항상 보인다. 카드 아래에는 이름·역할만 붙이고,
  이메일·전화 같은 상세 정보는 카드를 눌러 연 공유·상세 화면에 그대로 둔다.

## 인쇄 파일 내보내기 (PNG·PDF·공유)

- 화면 미리보기(`RepaintBoundary`)를 그대로 떠서 만든다. 별도 페인터가 없으므로 저장 PNG는
  화면과 같은 색·정렬·여백이다. 앞·뒤 미리보기는 둘 다 그려 두고 한 장만 보여, 화면을 바꾸지 않고 두 면을 뜬다.
- 「PNG 저장」: 지금 보이는 면, **1075 × 650px**. 「PDF 저장」: 앞·뒤 **2페이지**, 페이지 **97 × 61mm**.
  규격 값은 `lib/core/card_export.dart` 의 `ExportSpec` 한 곳에 있다.
- 재단·안전 여백 점선은 미리보기 경계 **밖**에 그려서 저장 파일에 들어가지 않는다. 화면에서는
  「재단·안전 여백 보기」 체크박스로 끄고 켠다(기본 켜짐).
- 파일은 MediaStore 다운로드 폴더에 저장하고(`app.dualcard/files` 채널, `MainActivity.kt`),
  저장 뒤 "저장했습니다"와 파일 이름·크기를 한 줄로 보여 준다. 파일 이름은 명함 이름에서
  쓸 수 없는 글자를 지워 만든다(`safeCardFileName`).
- 「공유」는 PNG 2장과 PDF를 저장한 뒤 안드로이드 공유 시트로 넘긴다. 공유할 앱이 없거나
  실패하면 "공유하지 못했습니다" 한 줄로 끝내고 화면은 그대로다. 안드로이드 10(API 29) 미만은
  저장을 지원하지 않고 그 사실을 알린다.
- 앱에 글꼴 파일을 넣지 않는다. 화면은 시스템 글꼴로 한글을 그리고, PDF는 그림이라 글꼴 임베드가 필요 없다.

## 메일 서명 한 번에 복사 (QR 포함)

- 명함을 저장할 때 「저장하고 메일 서명 복사 (QR 포함)」를 누르면 끝난다. QR을 따로 저장하거나
  이미지를 합성하지 않는다. 목록 메뉴와 공유 화면 서명 탭에도 같은 동작이 있다.
- 서명 속 QR은 공개 이미지 주소(`api.qrserver.com`)의 `<img>`이고, 웹카드 링크로 감싼다.
  data URI는 메일 클라이언트가 지우므로 쓰지 않는다. QR `<img>`가 막혀도 감싼 링크는 남는다.
  서명 HTML은 `spec/fixtures/signature-sample.html` 골든과 같은 문자열이다(#16 정본).
- QR 링크는 300바이트 예산을 지킨다. 넘으면 축약 프로필(소개·SNS·로고·웹사이트 제외)로 만든다.
- 클립보드에 서식(HTML+텍스트)을 넣으려고 네이티브 채널 `app.dualcard/clipboard`를 쓴다
  (`MainActivity.kt` 의 `ClipData.newHtmlText`). Flutter 기본 `Clipboard`는 text/plain만 넣는다.
- 채널이 없거나 실패하면 HTML 코드를 대신 넣고 "HTML 편집 모드에 붙여넣으세요"라고 알린다.
  그것도 안 되면 "클립보드에 넣지 못했습니다"와 확인할 곳을 알린다. 조용히 실패하지 않는다.
- QR 이미지 주소를 만들면 웹카드 URL(프로필 포함)이 api.qrserver.com 으로 전송된다. 화면 안내에 적는다.
- 앱의 「이메일 서명」 탭 QR 미리보기는 「QR 링크」 탭처럼 `qr_flutter`로 휴대폰에서 직접 그린다.
  릴리스 빌드는 `INTERNET` 권한이 없어 네트워크 이미지를 불러올 수 없고, 서명 메일에 들어가는
  QR 이미지(`api.qrserver.com`)는 받는 사람의 메일 클라이언트가 불러온다.

웹카드 프래그먼트의 짧은 키(`n`·`e`·`o`·`t`·`m`·`p`·`w`·`d`·`s`·`l`·`c`·`x`·`y`·`z`·`k`)와
서명 HTML은 `docs/index.html`의 생성기와 같은 규칙을 쓴다. 그래야 앱에서 만든 링크를
웹 명함이, 웹에서 만든 링크를 앱이 서로 읽는다.

## UI에 넣은 경고

- 「링크를 받은 사람은 영원히 봅니다」 + 「전화번호가 바뀌면 새 링크를 만들어 다시 공유」 — QR 탭
- 「QR과 NFC 태그는 인쇄한 뒤에는 내용을 바꿀 수 없습니다」 — QR 탭
- 「서명 HTML 4,500바이트 예산」과 초과 시 줄이는 방법 — 서명 탭
- 메일 서비스 이름(예: 네이버)을 「지원」으로 표기하지 않는다. 실제 계정 검증 전에는 제한 값을 단정하지 않는다.

## 개발

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

CI(`.github/workflows/flutter-ci.yml`)는 이 폴더를 `WORKING_DIR`로 잡고
`flutter analyze --no-fatal-infos` + `flutter test`만 돌린다. 릴리스 빌드·서명은 범위 밖이다.

## 미결·미검증

- 앱의 PNG·PDF 저장과 공유는 위젯 테스트(파일 이름·크기·PDF 2페이지·MediaBox·버튼·스낵바)와
  실제 파일 생성(1075 × 650 PNG, 1146 × 721 시트, 2페이지 PDF)으로만 확인했다. 안드로이드 기기에서
  다운로드 폴더에 보이는지, 공유 시트에 메일·메시지 앱이 뜨는지는 확인하지 못했다.
  Kotlin 쪽 `MainActivity.kt` 는 이 환경에 안드로이드 SDK가 없어 컴파일해 보지 못했다.
- 서식 복사는 `ClipData.newHtmlText` 네이티브 채널로 넣는다. 실기기 Gmail·네이버·Outlook 붙여넣기 결과는 아직 확인하지 않았다(테스트는 채널 호출·폴백 경로만 덮는다).
- 실기기 공유 시트(카카오톡·주소록·메일 앱으로 `.vcf` 전달)는 아직 확인하지 않았다. 받는 앱이 없거나 공유가 실패하면 연락처 내용 + 웹카드 링크를 복사하는 폴백을 탄다.
- `share_plus` 는 11.x 로 고정한다. 12.x 이상은 Android Gradle Plugin 8.12.1 이상을 요구하는데 이 프로젝트는 8.11.1 이다(Gradle/AGP 올리기는 별도 작업).
- 실기기에서 QR 스캔, 메일 서비스별 서명 붙여넣기, 주소록 저장은 아직 확인하지 않았다.
- 로고 이미지 선택은 `image_picker`(Android 사진 선택기)를 쓴다. 실기기 갤러리에서 직접 확인해야 한다. 테스트는 '고른 파일 바이트 → 리사이즈·인코딩' 경로(`prepareLogo`)만 덮는다.
- 목록 카드 미리보기는 위젯 테스트(비율·긴 글자·로고 캐시·20장 스크롤)로만 확인했다. 이 환경에 안드로이드 SDK·기기·에뮬레이터가 없어 화면으로는 보지 못했다.
- 디자인 화면도 위젯 테스트로만 확인했다(프리셋 8종·정렬·앞뒤·강조색·저장). 안드로이드 화면으로는 보지 못했다.
- NFC 태그는 v0 범위 밖이다.
