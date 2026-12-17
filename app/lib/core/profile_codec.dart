import 'dart:convert';

import 'card_identity.dart' show brandAccent, brandColorOf;
import 'card_profile.dart';

/// 웹 명함 페이지의 기준 주소. 링크 형식은 `docs/c.html#<압축 프로필>`이다.
///
/// GitHub Pages(main / docs)로 배포되는 주소라 앱 안에 고정한다.
/// 웹 편집기와 서명 QR도 같은 주소를 쓴다(`docs/card-identity.json`).
const String webcardBaseUrl = 'https://jjoljjol.github.io/dualcard/c.html';

/// QR 페이로드 목표 상한(바이트). `spec/webcard-spec.md` §2.
const int qrBudgetBytes = 300;

/// 짧은 키. `docs/index.html`·`docs/c.html`과 같아야 링크가 서로 호환된다.
///
/// `logoImage`(기기에서 고른 사진 로고, 최대 200KB)는 여기에 없다.
/// 사진 로고는 링크·QR에 싣지 않는다(`spec/card-design-spec.md` §6).
/// 링크에 실으면 QR 페이로드(300바이트 목표)를 넘는다.
const Map<String, String> shortKeys = <String, String>{
  'name': 'n',
  'englishName': 'e',
  'org': 'o',
  'title': 't',
  'email': 'm',
  'phone': 'p',
  'website': 'w',
  'intro': 'd',
  'sns': 's',
  'logoUrl': 'l',
  'brandColor': 'c',
  // 디자인 값. 웹카드(c.html)와 편집기(index.html)가 같은 키를 읽는다.
  // 프리셋 id·색 2개·정렬은 짧아서 축약 프로필에도 남긴다(spec/design-spec.md).
  'designPreset': 'x',
  'designAccent': 'y',
  'designAccent2': 'z',
  'designAlign': 'k',
};

/// 축약 프로필에서 빼는 필드(spec §2). 남는 것은 이름·소속·직함·이메일·전화다.
/// 디자인 값은 짧아서 여기서 빼지 않는다. 디자인을 잃으면 웹카드가 옛 모습으로 보인다.
const List<String> abbreviatedOmittedFields = <String>[
  'englishName',
  'intro',
  'sns',
  'logoUrl',
  'website',
];

/// UTF-8 바이트 수. 한글은 1자 = 3바이트라 문자 수로 세면 안 된다.
int utf8Length(String value) => utf8.encode(value).length;

/// 프로필 → 짧은 키 JSON → UTF-8 → base64url(패딩 없음).
///
/// 빈 필드는 빼서 QR 페이로드를 줄인다. 쿼리(`?`)는 쓰지 않는다(spec §1).
String encodeProfileFragment(CardProfile profile, {bool abbreviated = false}) {
  final short = <String, String>{};
  shortKeys.forEach((String field, String key) {
    if (abbreviated && abbreviatedOmittedFields.contains(field)) return;
    final value = profile.value(field);
    // 기본 CI 색은 링크에 싣지 않는다. 값이 같으면 QR 페이로드만 늘어난다.
    if (field == 'brandColor' && brandColorOf(value) == brandAccent) return;
    if (value.isNotEmpty) short[key] = value;
  });
  final bytes = utf8.encode(jsonEncode(short));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// 웹카드 링크 전체. QR과 공유 문구가 쓰는 값이다.
String webcardUrlFor(CardProfile profile, {bool abbreviated = false}) =>
    '$webcardBaseUrl#${encodeProfileFragment(profile, abbreviated: abbreviated)}';

/// 짧은 키 JSON → 필드 Map.
///
/// 입력은 프래그먼트만, `#`으로 시작하는 값, 링크 전체 모두 받는다.
/// 읽을 수 없으면 [FormatException]을 던진다.
Map<String, String> decodeProfileFragment(String input) {
  var text = input.trim();
  if (text.isEmpty) {
    throw const FormatException('빈 링크입니다.');
  }
  final hash = text.indexOf('#');
  if (hash >= 0) text = text.substring(hash + 1);
  if (text.isEmpty) {
    throw const FormatException('링크에 명함 정보가 없습니다.');
  }

  var encoded = text.replaceAll('-', '+').replaceAll('_', '/');
  while (encoded.length % 4 != 0) {
    encoded += '=';
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(base64Decode(encoded)));
  } on FormatException {
    throw const FormatException('명함 정보를 읽을 수 없습니다. 링크가 잘렸을 수 있습니다.');
  }
  if (decoded is! Map) {
    throw const FormatException('명함 정보 형식이 아닙니다.');
  }

  final reverse = <String, String>{
    for (final MapEntry<String, String> entry in shortKeys.entries)
      entry.value: entry.key,
  };
  final fields = <String, String>{};
  decoded.forEach((Object? key, Object? value) {
    if (key is! String || value is! String) return;
    final field = reverse[key];
    if (field != null) fields[field] = value;
  });
  return fields;
}

/// 링크 → 명함. [id]는 앱 안에서만 쓰는 식별자다.
CardProfile profileFromFragment(String input, {String id = 'from-link'}) =>
    CardProfile(id: id, fields: decodeProfileFragment(input));
