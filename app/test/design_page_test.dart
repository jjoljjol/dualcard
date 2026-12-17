import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/design_preset.dart';
import 'package:dualcard/ui/design_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await DesignPresets.load();
  });

  final CardProfile sample = CardProfile(
    id: 'p1',
    fields: const <String, String>{
      'name': '홍길동',
      'org': '(주)예시테크',
      'title': '제품팀 리더',
      'email': 'gildong@example.com',
      'phone': '010-0000-0000',
    },
  );

  /// 화면이 길어야 리스트가 시안·버튼까지 그린다(테스트 기본 화면은 600px).
  Future<void> pumpDesign(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: child));
    await tester.pumpAndSettle();
  }

  Color frontColor(WidgetTester tester) {
    final Finder card = find.descendant(
      of: find.byKey(const ValueKey<String>('designFront')),
      matching: find.byType(Container),
    );
    return (tester.widget<Container>(card.first).decoration! as BoxDecoration)
        .color!;
  }

  testWidgets('프리셋 썰네일 8개를 보여주고, 고르면 시안 배경이 바뀐다', (WidgetTester tester) async {
    await pumpDesign(tester, DesignPage(profile: sample));

    for (final String id in <String>[
      'minimal',
      'modern',
      'classic',
      'mono',
      'colorblock',
      'lineframe',
      'photo',
      'texture',
    ]) {
      expect(find.byKey(ValueKey<String>('preset-$id')), findsOneWidget);
    }

    final Color before = frontColor(tester);
    // 사진형은 배경이 어두워 바뀐 것이 바로 보인다.
    await tester.tap(find.byKey(const ValueKey<String>('preset-photo')));
    await tester.pumpAndSettle();

    expect(frontColor(tester), DesignPresets.byId('photo')!.backgroundColor);
    expect(frontColor(tester), isNot(before));
  });

  testWidgets('정렬·앞뒤 전환이 바로 반영된다', (WidgetTester tester) async {
    await pumpDesign(tester, DesignPage(profile: sample));

    await tester.tap(find.byKey(const ValueKey<String>('designAlign')));
    await tester.pumpAndSettle();

    final Text name = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('designFront')),
        matching: find.text('홍길동'),
      ),
    );
    expect(name.textAlign, TextAlign.center);

    await tester.tap(find.byKey(const ValueKey<String>('designSide')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('designBack')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('designFront')), findsNothing);
    expect(find.text('웹카드'), findsOneWidget);
  });

  testWidgets('강조색을 바꾸면 연락처 색에 반영된다', (WidgetTester tester) async {
    await pumpDesign(tester, DesignPage(profile: sample));

    await tester.tap(find.byKey(const ValueKey<String>('preset-minimal')));
    await tester.pumpAndSettle();

    final Finder swatches = find.descendant(
      of: find.byKey(const ValueKey<String>('accentSwatches')),
      matching: find.byType(InkWell),
    );
    expect(swatches, findsWidgets);
    // 두 번째 색(#0369A1)을 고른다.
    await tester.tap(swatches.at(2));
    await tester.pumpAndSettle();

    final Text contacts = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('designFront')),
        matching: find.text('010-0000-0000  ·  gildong@example.com'),
      ),
    );
    expect(contacts.style!.color, DesignPreset.parseHex('#0369A1', Colors.grey));
  });

  testWidgets('저장하면 디자인 값을 담은 명함을 돌려준다', (WidgetTester tester) async {
    DesignOutcome? outcome;
    await pumpDesign(
      tester,
      Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                outcome = await Navigator.of(context).push<DesignOutcome>(
                  MaterialPageRoute<DesignOutcome>(
                    builder: (_) => DesignPage(profile: sample),
                  ),
                );
              },
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('preset-texture')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    expect(outcome, isNotNull);
    expect(outcome!.profile.value('designPreset'), 'texture');
    expect(outcome!.profile.value('name'), '홍길동');
    expect(tester.takeException(), isNull);
  });
}
