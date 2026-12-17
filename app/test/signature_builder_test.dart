import 'package:dualcard/core/card_identity.dart' show signatureQrEndpoint;
import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/profile_codec.dart'
    show qrBudgetBytes, utf8Length, webcardUrlFor;
import 'package:dualcard/core/signature_builder.dart';
import 'package:flutter_test/flutter_test.dart';

/// 서명 HTML은 속성값을 escapeHtml로 넣는다. 기대값도 같은 규칙으로 만든다.
String cardLinkHref(String url) => escapeHtml(url);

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
    final cardLink = webcardUrlFor(sample);
    expect(
      html.contains('src="https://api.qrserver.com/v1/create-qr-code/?size=224x224'),
      isTrue,
    );
    expect(html.contains('width="112" height="112"'), isTrue);
    expect(html.contains('alt="웹 명함 QR 코드"'), isTrue);
    expect(html.contains('href="${cardLinkHref(cardLink)}"'), isTrue);
    // QR 이미지도 같은 웹카드 주소를 담는다(앱·웹 한 벌, #16 정본).
    expect(
      html.contains(
        Uri.encodeComponent(cardLink),
      ),
      isTrue,
    );
    expect(html.contains('data:'), isFalse);
    expect(html.contains(signatureQrEndpoint), isTrue);
  });

  test('300바이트를 넘는 명함도 서명이 성립하고, 축약 링크는 예산 안에 든다', () {
    // #16 정본은 서명 QR에 전체 링크를 쓴다(골든). 예산 초과는 화면이 알리고,
    // 인쇄·QR용 축약 링크는 profile_codec의 축약 규칙이 만든다.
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
    expect(utf8Length(webcardUrlFor(long)), greaterThan(qrBudgetBytes));
    expect(
      utf8Length(webcardUrlFor(long, abbreviated: true)),
      lessThanOrEqualTo(qrBudgetBytes),
    );
    // 긴 링크는 서명 HTML을 4,500바이트 위로 밀어 올린다(링크+QR에 두 번 들어간다).
    // 그래도 서명은 텍스트로 성립하고, 화면이 초과를 알린다.
    final html = buildSignatureHtml(long);
    expect(html.contains('data:'), isFalse);
    expect(html.contains('홍길동'), isTrue);
  });

  test('QR이 들어가도 서명은 4,500바이트 이하다', () {
    final html = buildSignatureHtml(sample);
    expect(signatureBytes(html), lessThanOrEqualTo(signatureBudgetBytes));
    expect(html.contains('alt="웹 명함 QR 코드"'), isTrue);
  });

  test('텍스트 서명 마지막 줄은 웹 명함 링크다', () {
    final lines = buildPlainSignature(sample).split('\n');
    expect(lines.last, webcardUrlFor(sample));
  });
}
