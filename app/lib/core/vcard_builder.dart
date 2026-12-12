import 'card_profile.dart';
import 'signature_builder.dart' show safeUrl;

/// vCard 3.0. iOS 주소록 호환이 가장 높아 4.0 대신 쓴다(`spec/webcard-spec.md` §3).
const String vCardVersion = '3.0';

/// 값 안의 `\`, `;`, `,`, 줄바꿈을 vCard 규칙대로 이스케이프한다.
String escapeVCard(String? value) {
  final text = (value ?? '').trim();
  return text
      .replaceAll(r'\', r'\\')
      .replaceAll(RegExp(r'\r\n|\r|\n'), r'\n')
      .replaceAll(';', r'\;')
      .replaceAll(',', r'\,');
}

/// 한국 이름을 성·이름으로 나눈다. 첫 글자가 성, 나머지가 이름이다.
({String family, String given}) splitKoreanName(String? name) {
  final normalized = (name ?? '').replaceAll(RegExp(r'\s+'), '');
  if (normalized.length >= 2) {
    return (family: normalized[0], given: normalized.substring(1));
  }
  return (family: normalized, given: '');
}

/// 명함 → `.vcf` 문자열. 줄바꿈은 CRLF이고 마지막 줄 뒤에도 CRLF를 붙인다.
///
/// `N` 필드는 필수다. 없으면 아이폰에서 이름 없는 연락처로 저장된다.
/// 사진(PHOTO)은 용량과 호환성 때문에 넣지 않는다.
String buildVCard(CardProfile profile) {
  final parts = splitKoreanName(profile.name);
  final lines = <String>[
    'BEGIN:VCARD',
    'VERSION:$vCardVersion',
    'N:${escapeVCard(parts.family)};${escapeVCard(parts.given)};;;',
    'FN:${escapeVCard(profile.name)}',
  ];
  if (profile.org.isNotEmpty) {
    lines.add('ORG:${escapeVCard(profile.org)}');
  }
  if (profile.title.isNotEmpty) {
    lines.add('TITLE:${escapeVCard(profile.title)}');
  }
  if (profile.email.isNotEmpty) {
    lines.add('EMAIL;TYPE=INTERNET:${escapeVCard(profile.email)}');
  }
  if (profile.phone.isNotEmpty) {
    lines.add('TEL;TYPE=CELL:${escapeVCard(profile.phone)}');
  }
  final website = safeUrl(profile.website);
  if (website.isNotEmpty) lines.add('URL:${escapeVCard(website)}');
  final sns = safeUrl(profile.sns);
  if (sns.isNotEmpty) lines.add('URL:${escapeVCard(sns)}');
  if (profile.intro.isNotEmpty) lines.add('NOTE:${escapeVCard(profile.intro)}');
  lines.add('END:VCARD');
  return '${lines.join('\r\n')}\r\n';
}

/// 내려받을 파일 이름. 주소록 앱은 확장자로 형식을 알아본다.
///
/// Android 공유 시트는 이 값을 파일 이름으로 쓴다. 그래서 경로 구분자·제어문자·
/// 윈도우 금지 문자를 지우고, 남는 것이 없으면 `dualcard.vcf` 로 대체한다.
String vCardFileName(CardProfile profile) {
  final cleaned = profile.name
      // 제어문자와 줄바꿈
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
      // 경로 구분자와 윈도우 금지 문자
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '')
      // 숨김 파일·상위 경로처럼 보이는 앞쪽 점
      .replaceAll(RegExp(r'^\.+'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final base = cleaned.isEmpty ? 'dualcard' : cleaned;
  final capped = base.length > 64 ? base.substring(0, 64) : base;
  return '$capped.vcf';
}
