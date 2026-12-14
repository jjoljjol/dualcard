import 'dart:convert';
import 'dart:io';

import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/design_preset.dart';
import 'package:dualcard/core/profile_codec.dart';
import 'package:dualcard/ui/card_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await DesignPresets.load();
  });

  test('디자인 프리셋 8종을 앱 에셋에서 읽는다', () {
    expect(DesignPresets.presets.length, 8);
    expect(
      DesignPresets.presets.map((DesignPreset p) => p.id),
      containsAll(<String>[
        'minimal',
        'modern',
        'classic',
        'mono',
        'colorblock',
        'lineframe',
        'photo',
        'texture',
      ]),
    );
    expect(DesignPresets.byId('classic')!.isCentered, isTrue);
  });

  test('앱 에셋과 웹 프리셋 파일의 값이 같다', () {
    // 정본은 docs/design-presets.json 이다. 앱 사본이 어긋나면 여기서 잡는다.
    final Map<String, dynamic> appJson =
        jsonDecode(File('assets/design_presets.json').readAsStringSync())
            as Map<String, dynamic>;
    final Map<String, dynamic> webJson =
        jsonDecode(File('../docs/design-presets.json').readAsStringSync())
            as Map<String, dynamic>;
    List<Map<String, dynamic>> presetsOf(Map<String, dynamic> json) =>
        (json['presets'] as List)
            .whereType<Map<String, dynamic>>()
            .map(DesignPreset.fromJson)
            .map((DesignPreset p) => p.toJson())
            .toList(growable: false);

    expect(presetsOf(appJson), presetsOf(webJson));
  });

  test('모든 프리셋이 본문 대비 4.5:1 이상이다', () {
    for (final DesignPreset preset in DesignPresets.presets) {
      expect(
        preset.contrastRatio,
        greaterThan(4.5),
        reason: '${preset.name} 프리셋 대비가 낮다',
      );
    }
  });

  test('프로필에 저장한 디자인 값을 읽는다', () {
    final CardProfile profile = CardProfile(
      id: 'p',
      fields: const <String, String>{
        'name': '홍길동',
        'designPreset': 'colorblock',
        'designAccent': '#123456',
        'designAlign': 'center',
      },
    );
    final DesignPreset design = DesignPresets.forProfile(profile);
    expect(design.id, 'colorblock');
    expect(design.accent, '#123456');
    expect(design.isCentered, isTrue);

    // 저장 JSON을 다시 읽어도 디자인 값이 남는다.
    final CardProfile restored = CardProfile.fromJson(profile.toJson());
    expect(restored.value('designPreset'), 'colorblock');
    expect(restored.value('designAlign'), 'center');
  });

  test('프리셋·색·정렬을 명함에 넣고 지울 수 있다', () {
    final CardProfile plain = CardProfile(
      id: 'p',
      fields: const <String, String>{'name': '홍길동'},
    );
    final CardProfile designed = DesignPresets.withDesign(
      plain,
      presetId: 'photo',
      accent: '#38BDF8',
      accent2: '#1E293B',
      align: 'center',
    );
    expect(designed.value('designPreset'), 'photo');
    expect(designed.value('designAccent'), '#38BDF8');
    expect(designed.value('designAccent2'), '#1E293B');
    expect(designed.value('designAlign'), 'center');

    // 빈 값은 저장 키를 지운다(프리셋 색으로 되돌리기).
    final cleared = DesignPresets.withDesign(designed, presetId: 'photo');
    expect(cleared.value('designPreset'), 'photo');
    expect(cleared.value('designAccent'), isEmpty);
    expect(cleared.value('designAlign'), isEmpty);
  });

  test('디자인 값을 실은 링크도 프리셋 8종 모두 QR 300바이트 안에 든다', () {
    for (final DesignPreset preset in DesignPresets.presets) {
      final CardProfile profile = DesignPresets.withDesign(
        CardProfile(
          id: 'p',
          fields: const <String, String>{
            'name': '홍길동',
            'org': '(주)예시테크',
            'title': '제품팀 리더',
            'email': 'gildong@example.com',
            'phone': '010-0000-0000',
          },
        ),
        presetId: preset.id,
        accent: '#B45309',
        accent2: '#E2D7C5',
        align: 'center',
      );

      // 링크를 연 웹카드가 같은 디자인으로 그리려면 값이 링크에 남아야 한다(짧은 키 x·y·z·k).
      final Map<String, String> decoded = decodeProfileFragment(
        encodeProfileFragment(profile),
      );
      expect(decoded['designPreset'], preset.id);
      expect(decoded['designAccent'], '#B45309');
      expect(decoded['designAccent2'], '#E2D7C5');
      expect(decoded['designAlign'], 'center');

      // 축약 프로필에도 디자인 값은 남는다.
      final Map<String, String> short = decodeProfileFragment(
        encodeProfileFragment(profile, abbreviated: true),
      );
      expect(short['designPreset'], preset.id);

      // QR이 쓰는 링크는 300바이트 이하여야 한다.
      expect(
        utf8Length(webcardUrlFor(profile, abbreviated: true)),
        lessThanOrEqualTo(qrBudgetBytes),
        reason: '${preset.name} 프리셋의 QR 링크가 300바이트를 넘었다',
      );
    }
  });

  test('웹카드와 웹 편집기가 같은 디자인 키를 읽는다', () {
    final File cHtml = File('../docs/c.html');
    final File indexHtml = File('../docs/index.html');
    expect(cHtml.existsSync(), isTrue);
    expect(indexHtml.existsSync(), isTrue);

    final String c = cHtml.readAsStringSync();
    final String index = indexHtml.readAsStringSync();
    expect(c.contains("x:'designPreset'"), isTrue);
    expect(c.contains("y:'designAccent'"), isTrue);
    expect(c.contains("z:'designAccent2'"), isTrue);
    expect(c.contains("k:'designAlign'"), isTrue);
    // 웹카드도 프리셋 정본 파일을 읽는다.
    expect(c.contains('design-presets.json'), isTrue);

    expect(index.contains("designPreset:'x'"), isTrue);
    expect(index.contains("designAccent:'y'"), isTrue);
    expect(index.contains("designAccent2:'z'"), isTrue);
    expect(index.contains("designAlign:'k'"), isTrue);
  });

  test('웹 내보내기 옆에 인쇄 안내가 있다', () {
    final String js = File('../docs/design.js').readAsStringSync();
    expect(js.contains('인쇄소에 주세요'), isTrue);
    expect(js.contains('실제 색·재단 결과는 인쇄소에 확인'), isTrue);
  });

  testWidgets('저장된 디자인이 카드 배경·글자색·정렬에 반영된다', (WidgetTester tester) async {
    final CardProfile profile = CardProfile(
      id: 'p',
      fields: const <String, String>{
        'name': '홍길동',
        'org': '(주)예시테크',
        'title': '제품팀 리더',
        'email': 'gildong@example.com',
        'designPreset': 'photo',
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: CardPreview(profile: profile, width: 300))),
    );

    final DesignPreset design = DesignPresets.byId('photo')!;
    final Container container = tester.widget<Container>(
      find.byType(Container).first,
    );
    expect((container.decoration! as BoxDecoration).color, design.backgroundColor);

    final Text name = tester.widget<Text>(find.text('홍길동'));
    expect(name.style!.color, design.inkColor);

    final Text role = tester.widget<Text>(find.text('제품팀 리더 · (주)예시테크'));
    expect(role.style!.color, design.inkColor);

    final Text contacts = tester.widget<Text>(find.text('gildong@example.com'));
    expect(contacts.style!.color, design.accentColor);
  });

  testWidgets('정렬 값이 가운데면 카드 글자도 가운데다', (WidgetTester tester) async {
    final CardProfile profile = CardProfile(
      id: 'p',
      fields: const <String, String>{
        'name': '홍길동',
        'designPreset': 'classic',
        'designAlign': 'center',
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: CardPreview(profile: profile, width: 300))),
    );

    final Text name = tester.widget<Text>(find.text('홍길동'));
    expect(name.textAlign, TextAlign.center);
  });

  testWidgets('디자인 값이 없으면 기본 카드로 그린다', (WidgetTester tester) async {
    final CardProfile profile = CardProfile(
      id: 'p',
      fields: const <String, String>{'name': '홍길동'},
    );

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: CardPreview(profile: profile, width: 300))),
    );

    final Container container = tester.widget<Container>(
      find.byType(Container).first,
    );
    expect(
      (container.decoration! as BoxDecoration).color,
      DesignPresets.fallback.backgroundColor,
    );
    expect(tester.takeException(), isNull);
  });
}
