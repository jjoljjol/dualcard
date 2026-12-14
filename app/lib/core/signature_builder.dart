import 'card_identity.dart';
import 'card_profile.dart';
import 'profile_codec.dart' show qrBudgetBytes, utf8Length, webcardUrlFor;

/// 서명 HTML 예산(UTF-8 바이트). `spec/signature-spec.md` §1.
///
/// 메일 서비스별 실제 제한은 아직 검증되지 않았다. 여유를 둔 상한으로만 쓴다.
const int signatureBudgetBytes = 4500;

String _clean(String? value) => (value ?? '').trim();

String escapeHtml(String? value) => _clean(value)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

/// `http(s)://`만 허용한다. 스킴이 없고 도메인처럼 보이면 https를 붙인다.
/// 그 밖의 스킴(`javascript:` 등)은 빈 문자열로 버린다(spec §3).
String safeUrl(String? value) {
  final url = _clean(value);
  if (url.isEmpty) return '';
  if (RegExp(r'^https?://', caseSensitive: false).hasMatch(url)) return url;
  if (RegExp(
    r'^[\w.-]+\.[a-z]{2,}(/\S*)?$',
    caseSensitive: false,
  ).hasMatch(url)) {
    return 'https://$url';
  }
  return '';
}

/// 링크에 보여줄 짧은 주소. 스킴과 끝 슬래시를 뺀다.
String displayUrl(String url) => url
    .replaceFirst(RegExp(r'^https?://', caseSensitive: false), '')
    .replaceFirst(RegExp(r'/$'), '');

/// `tel:` 링크용 숫자. `+`와 숫자만 남긴다.
String telDigits(String phone) => phone.replaceAll(RegExp(r'[^+\d]'), '');

/// 서명에 넣는 QR 이미지 주소. `docs/index.html`의 `signatureQrUrl`와 같은 규칙이다.
///
/// 링크를 그대로 `data` 파라미터로 넘기므로, QR 주소를 만들면 웹카드 URL이
/// api.qrserver.com 으로 전송된다. 화면 안내에도 이 사실을 적는다.
String signatureQrImageUrl(String webcardUrl) =>
    '$signatureQrEndpoint'
    '?size=${signatureQrImagePx}x$signatureQrImagePx'
    '&ecc=$signatureQrErrorCorrection'
    '&qzone=$signatureQrQuietZone'
    '&data=${Uri.encodeComponent(webcardUrl)}';

/// 서명에 넣을 웹 명함 링크와 그 QR 이미지 주소.
class SignatureQr {
  const SignatureQr({
    required this.webcardUrl,
    required this.imageUrl,
    required this.abbreviated,
  });

  final String webcardUrl;
  final String imageUrl;

  /// 300바이트 예산을 넘어 축약 프로필을 썼는지.
  final bool abbreviated;

  bool get hasQr => imageUrl.isNotEmpty;
}

/// 서명 속 QR은 300바이트 예산을 지킨다(`spec/webcard-spec.md` §2).
///
/// 전체 링크가 넘으면 축약 프로필(이름·소속·직함·이메일·전화)로 만든다.
/// 샘플 프로필처럼 예산 안이면 링크·QR이 그대로다(골든 `spec/fixtures/signature-sample.html`).
SignatureQr signatureQrFor(CardProfile profile) {
  final full = webcardUrlFor(profile);
  if (utf8Length(full) <= qrBudgetBytes) {
    return SignatureQr(
      webcardUrl: full,
      imageUrl: signatureQrImageUrl(full),
      abbreviated: false,
    );
  }
  final short = webcardUrlFor(profile, abbreviated: true);
  return SignatureQr(
    webcardUrl: short,
    imageUrl: signatureQrImageUrl(short),
    abbreviated: true,
  );
}

/// 이메일 서명 HTML. `docs/index.html`의 `buildSignature`와 같은 문자열을 만든다.
/// 같은지 확인하는 테스트: `app/test/card_identity_test.dart`(골든 파일
/// `spec/fixtures/signature-sample.html`, 생성 `scripts/card-identity.mjs`).
///
/// 인라인 스타일 `<table>` 하나와 Outlook 조건부 주석만 쓴다.
/// `<style>`·flex·grid·웹폰트·data URI는 넣지 않는다.
String buildSignatureHtml(CardProfile profile) {
  final name = escapeHtml(profile.name).isEmpty
      ? '이름'
      : escapeHtml(profile.name);
  final englishName = escapeHtml(profile.englishName);
  final org = escapeHtml(profile.org);
  final title = escapeHtml(profile.title);
  final intro = escapeHtml(profile.intro);
  final email = _clean(profile.email);
  final phone = _clean(profile.phone);
  final website = safeUrl(profile.website);
  final sns = safeUrl(profile.sns);
  final logo = safeUrl(profile.logoUrl);
  final accent = brandColorOf(profile.brandColor);
  final target = signatureQrFor(profile);
  final cardLink = target.webcardUrl;
  final qr = target.imageUrl;
  final lines = <String>[];

  lines.add(
    '<!--[if mso]><table role="presentation" width="680" cellpadding="0" cellspacing="0" border="0">'
    '<tr><td style="font-family:$signatureFontFamily;"><![endif]-->',
  );
  lines.add(
    '<table role="presentation" cellpadding="0" cellspacing="0" border="0" '
    'style="border-collapse:collapse;mso-table-lspace:0pt;mso-table-rspace:0pt;'
    'font-family:$signatureFontFamily;color:$brandInk;">',
  );
  lines.add('<tr>');

  if (logo.isNotEmpty) {
    lines.add(
      '<td valign="top" style="padding:2px 14px 2px 0;"><img src="${escapeHtml(logo)}" '
      'width="120" height="40" alt="${org.isNotEmpty ? org : name} 로고" '
      'style="display:block;border:0;outline:none;text-decoration:none;"></td>',
    );
  }

  lines.add(
    '<td valign="top" style="border-left:'
    '${signatureAccentBarPx}px solid $accent;padding:2px 0 2px 14px;">',
  );
  lines.add(
    '<div style="font-size:18px;line-height:24px;font-weight:bold;color:$brandInk;">$name'
    '${englishName.isNotEmpty ? ' <span style="font-size:13px;font-weight:normal;color:$brandMuted;">$englishName</span>' : ''}'
    '</div>',
  );

  final role = <String>[
    title,
    org,
  ].where((String v) => v.isNotEmpty).join(' · ');
  if (role.isNotEmpty) {
    lines.add(
      '<div style="font-size:13px;line-height:19px;color:#334155;padding-top:2px;">$role</div>',
    );
  }
  if (intro.isNotEmpty) {
    lines.add(
      '<div style="font-size:13px;line-height:19px;color:$brandMuted;padding-top:4px;">$intro</div>',
    );
  }

  final contacts = <String>[];
  if (email.isNotEmpty) {
    contacts.add(
      '<a href="mailto:${escapeHtml(email)}" style="color:$accent;text-decoration:none;">${escapeHtml(email)}</a>',
    );
  }
  if (phone.isNotEmpty) {
    contacts.add(
      '<a href="tel:${escapeHtml(telDigits(phone))}" style="color:$accent;text-decoration:none;">${escapeHtml(phone)}</a>',
    );
  }
  if (website.isNotEmpty) {
    contacts.add(
      '<a href="${escapeHtml(website)}" style="color:$accent;text-decoration:none;">${escapeHtml(displayUrl(website))}</a>',
    );
  }
  if (sns.isNotEmpty) {
    contacts.add(
      '<a href="${escapeHtml(sns)}" style="color:$accent;text-decoration:none;">SNS</a>',
    );
  }
  if (contacts.isNotEmpty) {
    lines.add(
      '<div style="font-size:13px;line-height:20px;color:#334155;padding-top:6px;">'
      '${contacts.join(' &nbsp;|&nbsp; ')}</div>',
    );
  }

  lines.add('</td>');
  lines.add(
    '<td valign="top" style="padding:2px 0 0 18px;">'
    '<a href="${escapeHtml(cardLink)}" style="text-decoration:none;">'
    '<img src="${escapeHtml(qr)}" width="$signatureQrDisplayPx" '
    'height="$signatureQrDisplayPx" alt="웹 명함 QR 코드" '
    'style="display:block;border:0;outline:none;text-decoration:none;"></a>'
    '<div style="font-size:11px;line-height:15px;color:$brandMuted;padding-top:4px;text-align:center;">웹 명함</div></td>',
  );
  lines.add('</tr></table>');
  lines.add('<!--[if mso]></td></tr></table><![endif]-->');
  return lines.join('\n');
}

/// HTML을 못 받는 곳에 붙일 텍스트 서명(spec §2).
String buildPlainSignature(CardProfile profile) {
  final out = <String>[];
  final nameLine =
      profile.name +
      (profile.englishName.isNotEmpty ? ' (${profile.englishName})' : '');
  if (nameLine.trim().isNotEmpty) out.add(nameLine);
  final role = <String>[
    profile.title,
    profile.org,
  ].where((String v) => v.isNotEmpty).join(' · ');
  if (role.isNotEmpty) out.add(role);
  if (profile.intro.isNotEmpty) out.add(profile.intro);
  final contacts = <String>[
    profile.email,
    profile.phone,
    safeUrl(profile.website),
    safeUrl(profile.sns),
  ].where((String v) => v.isNotEmpty).toList();
  if (contacts.isNotEmpty) out.add(contacts.join(' | '));
  // 이미지가 막힌 메일 클라이언트에서도 명함을 열 수 있게 링크를 남긴다.
  out.add(signatureQrFor(profile).webcardUrl);
  return out.join('\n');
}

/// 서명 HTML의 UTF-8 바이트 수.
int signatureBytes(String html) => utf8Length(html);

/// 예산 초과 여부.
bool isSignatureOverBudget(String html) =>
    signatureBytes(html) > signatureBudgetBytes;
