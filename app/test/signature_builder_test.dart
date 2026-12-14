import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/profile_codec.dart'
    show qrBudgetBytes, utf8Length, webcardUrlFor;
import 'package:dualcard/core/signature_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sample = CardProfile(
    id: 'p1',
    fields: const <String, String>{
      'name': '홍길동',
      'englishName': 'Gildong Hong',
      'org': '(주)예시테크',
      'title': '제품팀 리더',
      'email': 'gildong@example.com',
      'phone': '010-0000-0000',
      'website': 'https://example.com',
      'intro': '제품을 만듭니다.',
      'sns': 'https://example.com/@gildong',
      'logoUrl': 'https://example.com/logo.png',
    },
  );

  test('서명 HTML이 4,500바이트 이하다', () {
    final html = buildSignatureHtml(sample);
    expect(signatureBytes(html), lessThanOrEqualTo(signatureBudgetBytes));
    expect(isSignatureOverBudget(html), isFalse);
  });

  test('금지 요소(style 블록·flex·grid·웹폰트·data URI)가 없다', () {
    final html = buildSignatureHtml(sample).toLowerCase();
    expect(html.contains('<style'), isFalse);
    expect(html.contains('display:flex'), isFalse);
    expect(html.contains('display:grid'), isFalse);
    expect(html.contains('data:'), isFalse);
    expect(html.contains('@font-face'), isFalse);
    expect(html.contains('class='), isFalse);
  });

  test('인라인 테이블과 Outlook 조건부 주석을 쓴다', () {
    final html = buildSignatureHtml(sample);
    expect(html.contains('<table role="presentation"'), isTrue);
    expect(html.contains('<!--[if mso]>'), isTrue);
    expect(
      html.contains('<!--[if mso]></td></tr></table><![endif]-->'),
      isTrue,
    );
    expect(html.contains('border-collapse:collapse'), isTrue);
  });

  test('사용자 입력을 HTML 이스케이프한다', () {
    final hostile = CardProfile(
      id: 'x',
      fields: const <String, String>{
        'name': '<script>alert(1)</script>',
        'org': 'a & b',
      },
    );
    final html = buildSignatureHtml(hostile);
    expect(html.contains('<script>'), isFalse);
    expect(html.contains('&lt;script&gt;'), isTrue);
    expect(html.contains('a &amp; b'), isTrue);
  });

  test('http(s)가 아닌 링크는 버린다', () {
    final hostile = CardProfile(
      id: 'x',
      fields: const <String, String>{
        'name': '홍길동',
        'website': 'javascript:alert(1)',
        'sns': 'data:text/html,<b>x</b>',
      },
    );
    final html = buildSignatureHtml(hostile);
    expect(html.contains('javascript:'), isFalse);
    expect(html.contains('data:text/html'), isFalse);
  });

  test('로고는 width·height·alt를 가진 img로 넣는다', () {
    final html = buildSignatureHtml(sample);
    expect(html.contains('<img src="https://example.com/logo.png"'), isTrue);
    expect(html.contains('width="120" height="40"'), isTrue);
    expect(html.contains('alt="(주)예시테크 로고"'), isTrue);
  });

  test('텍스트 서명은 이름·직함/소속·소개·연락처 순서다', () {
    final lines = buildPlainSignature(sample).split('\n');
    expect(lines[0], '홍길동 (Gildong Hong)');
    expect(lines[1], '제품팀 리더 · (주)예시테크');
    expect(lines[2], '제품을 만듭니다.');
    expect(lines[3], contains('gildong@example.com'));
  });

  test('빈 필드는 줄을 만들지 않는다', () {
    final minimal = CardProfile(
      id: 'm',
      fields: const <String, String>{'name': '홍길동'},
    );
    final html = buildSignatureHtml(minimal);
    expect(html.contains('mailto:'), isFalse);
    expect(html.contains('tel:'), isFalse);
    // 텍스트 서명은 이름 다음에 웹 명함 링크 한 줄만 더 둔다.
    expect(buildPlainSignature(minimal).split('\n').first, '홍길동');
  });

  test('서명에 QR 이미지(공개 URL)와 감싼 링크가 들어간다', () {
    final html = buildSignatureHtml(sample);
    final qr = signatureQrFor(sample);
    expect(
      html.contains('src="https://api.qrserver.com/v1/create-qr-code/?size=224x224'),
      isTrue,
    );
    expect(html.contains('width="112" height="112"'), isTrue);
    expect(html.contains('alt="웹 명함 QR"'), isTrue);
    expect(html.contains('<a href="${qr.webcardUrl}"'), isTrue);
    expect(html.contains('data:'), isFalse);
    expect(html.contains(qrImageEndpoint), isTrue);
  });

  test('QR 이미지를 빼도 명함 링크는 남는다', () {
    final html = buildSignatureHtml(sample, includeQr: false);
    final qr = signatureQrFor(sample);
    expect(html.contains('api.qrserver.com'), isFalse);
    expect(html.contains('<a href="${qr.webcardUrl}"'), isTrue);
    expect(html.contains('명함 열기'), isTrue);
  });

  test('QR 링크는 300바이트 예산을 지킨다 — 넘으면 축약 프로필을 쓴다', () {
    final long = CardProfile(
      id: 'long',
      fields: <String, String>{
        'name': '홍길동',
        'org': '(주)예시테크',
        'title': '제품팀 리더',
        'email': 'gildong@example.com',
        'phone': '010-0000-0000',
        'website': 'https://example.com/very/long/path/that/keeps/going',
        'intro': '가' * 200,
        'sns': 'https://example.com/@gildong',
      },
    );
    final qr = signatureQrFor(long);
    expect(qr.abbreviated, isTrue);
    expect(utf8Length(qr.webcardUrl), lessThanOrEqualTo(qrBudgetBytes));
    // 축약 프로필은 소개·웹사이트·SNS를 링크에 넣지 않는다.
    expect(utf8Length(webcardUrlFor(long)), greaterThan(qrBudgetBytes));
    expect(
      buildSignatureHtml(long).split('\n').length,
      lessThan(80),
    );
  });

  test('QR이 들어가도 서명은 4,500바이트 이하다', () {
    final html = buildSignatureHtml(sample);
    expect(signatureBytes(html), lessThanOrEqualTo(signatureBudgetBytes));
    expect(html.contains('alt="웹 명함 QR"'), isTrue);
  });

  test('텍스트 서명 마지막 줄은 웹 명함 링크다', () {
    final lines = buildPlainSignature(sample).split('\n');
    expect(lines.last, signatureQrFor(sample).webcardUrl);
  });
}
