/// 명함·서명 디자인 값. 정본은 `docs/card-identity.json` 이다.
///
/// 웹(`docs/card.css`, `docs/index.html`, `docs/c.html`)과 앱이 같은 값을 쓴다.
/// 값이 JSON 과 다르면 `app/test/card_identity_test.dart` 가 실패한다.
/// 색은 6자리 16진수 소문자로 쓴다. 대소문자가 다르면 문자열 비교가 깨진다.
library;

/// 명함 비율. 91 × 55 mm.
const int cardWidthMm = 91;
const int cardHeightMm = 55;

/// 인쇄용 재단·안전 여백과 해상도.
const int cardBleedMm = 3;
const int cardSafeMarginMm = 4;
const int cardPrintDpi = 300;

/// 회사 CI 기본색과 공통 색.
const String brandInk = '#101b2d';
const String brandMuted = '#5b6b7c';
const String brandLine = '#d9e1ea';
const String brandPaper = '#ffffff';
const String brandSurface = '#f4f6fa';
const String brandAccent = '#2f6bff';
const String brandAccentDark = '#1d4ed8';
const String brandNight = '#0b1730';

/// 서명 규격. QR은 224px 이미지를 112px로 보여 준다.
const int signatureAccentBarPx = 3;
const String signatureFontFamily =
    "Arial,'Malgun Gothic','Apple SD Gothic Neo',sans-serif";
const int signatureQrImagePx = 224;
const int signatureQrDisplayPx = 112;
const String signatureQrErrorCorrection = 'M';
const int signatureQrQuietZone = 1;

/// QR 이미지 서비스. 키가 필요 없고, 링크를 그대로 data 파라미터로 넘긴다.
const String signatureQrEndpoint =
    'https://api.qrserver.com/v1/create-qr-code/';

/// 회사 대표색을 6자리 16진수로 맞춘다. 값이 없거나 형식이 틀리면 기본 CI 색이다.
String brandColorOf(String? raw) {
  final value = (raw ?? '').trim().toLowerCase();
  if (RegExp(r'^#[0-9a-f]{6}$').hasMatch(value)) return value;
  if (RegExp(r'^[0-9a-f]{6}$').hasMatch(value)) return '#$value';
  return brandAccent;
}
