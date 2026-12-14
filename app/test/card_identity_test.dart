import 'dart:convert';
import 'dart:io';

import 'package:dualcard/core/card_identity.dart';
import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/profile_codec.dart';
import 'package:dualcard/core/signature_builder.dart';
import 'package:flutter_test/flutter_test.dart';

/// `flutter test` 는 `app/` 에서 돈다. 레포 루트는 한 단계 위다.
File _repoFile(String path) => File('../$path');

CardProfile _sampleProfile() {
  final json =
      jsonDecode(
            _repoFile('spec/fixtures/signature-sample.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  return CardProfile(
    id: 'sample',
    fields: json.map(
      (String key, dynamic value) => MapEntry<String, String>(key, value as String),
    ),
  );
}

void main() {
  final identity =
      jsonDecode(_repoFile('docs/card-identity.json').readAsStringSync())
          as Map<String, dynamic>;

  test('명함·서명 값이 docs/card-identity.json 과 같다', () {
    final card = identity['card'] as Map<String, dynamic>;
    expect(card['widthMm'], cardWidthMm);
    expect(card['heightMm'], cardHeightMm);
    expect(card['bleedMm'], cardBleedMm);
    expect(card['safeMarginMm'], cardSafeMarginMm);
    expect(card['printDpi'], cardPrintDpi);

    final brand = identity['brand'] as Map<String, dynamic>;
    expect(brand['ink'], brandInk);
    expect(brand['muted'], brandMuted);
    expect(brand['line'], brandLine);
    expect(brand['paper'], brandPaper);
    expect(brand['surface'], brandSurface);
    expect(brand['accent'], brandAccent);
    expect(brand['accentDark'], brandAccentDark);
    expect(brand['night'], brandNight);

    final signature = identity['signature'] as Map<String, dynamic>;
    expect(signature['budgetBytes'], signatureBudgetBytes);
    expect(signature['accentBarPx'], signatureAccentBarPx);
    expect(signature['fontFamily'], signatureFontFamily);
    expect(signature['qrImagePx'], signatureQrImagePx);
    expect(signature['qrDisplayPx'], signatureQrDisplayPx);
    expect(signature['qrErrorCorrection'], signatureQrErrorCorrection);
    expect(signature['qrQuietZone'], signatureQrQuietZone);
    expect(signature['qrEndpoint'], signatureQrEndpoint);

    final webcard = identity['webcard'] as Map<String, dynamic>;
    expect(webcard['baseUrl'], webcardBaseUrl);
    expect(webcard['qrBudgetBytes'], qrBudgetBytes);
  });

  test('서명에 웹 명함 QR이 링크와 함께 들어간다', () {
    final profile = _sampleProfile();
    final html = buildSignatureHtml(profile);

    expect(html.contains('$signatureQrEndpoint?size=224x224&amp;ecc=M&amp;qzone=1&amp;data='), isTrue);
    expect(html.contains(Uri.encodeComponent(webcardUrlFor(profile))), isTrue);
    expect(html.contains('href="${webcardUrlFor(profile)}"'), isTrue);
    expect(html.contains('alt="웹 명함 QR 코드"'), isTrue);
    expect(html.contains('width="112" height="112"'), isTrue);
    expect(isSignatureOverBudget(html), isFalse);
  });

  test('웹 빌더와 앱 빌더의 서명이 같은 문자열이다(골든)', () {
    // 골든은 scripts/card-identity.mjs 가 docs/index.html 의 빌더로 만든다.
    final fixture = _repoFile('spec/fixtures/signature-sample.html')
        .readAsStringSync()
        .trimRight();
    expect(buildSignatureHtml(_sampleProfile()).trimRight(), fixture);
  });

  test('회사 대표색이 서명 강조선과 링크 색에 들어간다', () {
    final teal = buildSignatureHtml(
      CardProfile(
        id: 'c',
        fields: const <String, String>{
          'name': '홍길동',
          'email': 'gildong@example.com',
          'brandColor': '#0F766E',
        },
      ),
    );
    expect(teal.contains('border-left:3px solid #0f766e'), isTrue);
    expect(teal.contains('color:#0f766e;text-decoration:none;'), isTrue);

    final wrong = buildSignatureHtml(
      CardProfile(
        id: 'c',
        fields: const <String, String>{'name': '홍길동', 'brandColor': 'navy'},
      ),
    );
    expect(wrong.contains('border-left:3px solid $brandAccent'), isTrue);
  });

  test('기본 CI 색은 링크에 싣지 않고, 다른 색만 싣는다', () {
    final base = CardProfile(
      id: 'p',
      fields: const <String, String>{'name': '홍길동'},
    );

    final withDefault = decodeProfileFragment(
      encodeProfileFragment(base.withField('brandColor', brandAccent)),
    );
    expect(withDefault.containsKey('brandColor'), isFalse);

    final withTeal = decodeProfileFragment(
      encodeProfileFragment(base.withField('brandColor', '#0f766e')),
    );
    expect(withTeal['brandColor'], '#0f766e');

    expect(
      utf8Length(webcardUrlFor(base.withField('brandColor', '#0f766e'))),
      lessThanOrEqualTo(qrBudgetBytes),
    );
  });
}
