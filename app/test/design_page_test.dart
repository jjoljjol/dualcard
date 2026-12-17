import 'dart:typed_data';

import 'package:dualcard/core/card_files.dart';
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

  /// 내보내기는 실제 시간(이미지 인코딩)이 걸린다. 진행 표시가 계속 돌아
  /// `pumpAndSettle` 이 끝나지 않으므로, 프레임과 실제 시간을 번갈아 준다.
  Future<void> settleExport(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump();
  }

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

  testWidgets('프리셋 썸네일 8개를 보여주고, 고르면 시안 배경이 바뀐다', (WidgetTester tester) async {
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

    // 화면 문구로 본다. 앞·뒤 미리보기는 둘 다 그려 두고 한 장만 보인다.
    expect(find.text('뒷면 시안'), findsOneWidget);
    expect(find.text('PNG 저장 (뒷면)'), findsOneWidget);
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

  testWidgets('PNG 저장을 누르면 파일 이름과 크기를 알려 준다', (WidgetTester tester) async {
    final _FakeSink sink = _FakeSink();
    await pumpDesign(tester, DesignPage(profile: sample, sink: sink));

    await tester.tap(find.byKey(const ValueKey<String>('designPng')));
    await settleExport(tester);

    expect(sink.saved, hasLength(1));
    expect(sink.saved.first.name, '홍길동-앞면.png');
    expect(sink.saved.first.mimeType, 'image/png');
    expect(find.textContaining('저장했습니다'), findsOneWidget);
    expect(find.textContaining('홍길동-앞면.png'), findsWidgets);
  });

  testWidgets('PDF 저장은 앞·뒤 2페이지를 만든다', (WidgetTester tester) async {
    final _FakeSink sink = _FakeSink();
    await pumpDesign(tester, DesignPage(profile: sample, sink: sink));

    await tester.tap(find.byKey(const ValueKey<String>('designPdf')));
    await settleExport(tester);

    expect(sink.saved, hasLength(1));
    final _Saved file = sink.saved.first;
    expect(file.name, '홍길동.pdf');
    expect(file.mimeType, 'application/pdf');
    final String text = String.fromCharCodes(sink.bytesOf(file.name));
    expect(text.startsWith('%PDF-1.4'), isTrue);
    expect(RegExp(r'/Type /Page ').allMatches(text).length, 2);
    expect(text.contains('/MediaBox [0 0 274.96 172.91]'), isTrue);
    expect(find.textContaining('앞·뒤 2페이지'), findsOneWidget);
  });

  testWidgets('공유는 PNG 2장과 PDF를 저장한 뒤 공유 시트로 넘긴다', (WidgetTester tester) async {
    final _FakeSink sink = _FakeSink();
    await pumpDesign(tester, DesignPage(profile: sample, sink: sink));

    await tester.tap(find.byKey(const ValueKey<String>('designShare')));
    await settleExport(tester);

    expect(sink.saved.map((_Saved f) => f.name), <String>[
      '홍길동-앞면.png',
      '홍길동-뒷면.png',
      '홍길동.pdf',
    ]);
    expect(sink.shareCalled, isTrue);
    expect(sink.sharedUris, hasLength(3));
    expect(find.textContaining('공유할 앱을 고르세요'), findsOneWidget);
  });

  testWidgets('저장이 실패하면 한 줄로 알리고 화면은 그대로다', (WidgetTester tester) async {
    final _FakeSink sink = _FakeSink(failSave: true);
    await pumpDesign(tester, DesignPage(profile: sample, sink: sink));

    await tester.tap(find.byKey(const ValueKey<String>('designPng')));
    await settleExport(tester);

    expect(find.textContaining('PNG를 저장하지 못했습니다'), findsOneWidget);
    expect(find.textContaining('저장 공간이 부족합니다'), findsOneWidget);
    // 화면은 그대로다. 다시 누를 수 있다.
    expect(
      tester.widget<FilledButton>(find.byKey(const ValueKey<String>('designPng'))).onPressed,
      isNotNull,
    );
  });
}

/// 테스트용 저장·공유 통로. 파일을 실제로 쓰지 않는다.
class _FakeSink implements CardFileSink {
  _FakeSink({this.failSave = false});

  final bool failSave;
  final List<_Saved> saved = <_Saved>[];
  bool shareCalled = false;
  List<String> sharedUris = <String>[];

  Uint8List bytesOf(String name) =>
      saved.firstWhere((_Saved f) => f.name == name).bytes;

  @override
  Future<SavedCardFile> save({
    required String name,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    if (failSave) {
      throw Exception('저장 공간이 부족합니다.');
    }
    saved.add(_Saved(name: name, bytes: bytes, mimeType: mimeType));
    return SavedCardFile(
      uri: 'content://test/${saved.length}',
      name: name,
      bytes: bytes.length,
    );
  }

  @override
  Future<bool> share({
    required List<String> uris,
    required String mimeType,
    required String subject,
  }) async {
    shareCalled = true;
    sharedUris = uris;
    return true;
  }
}

class _Saved {
  const _Saved({required this.name, required this.bytes, required this.mimeType});

  final String name;
  final Uint8List bytes;
  final String mimeType;
}
