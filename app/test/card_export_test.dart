import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dualcard/core/card_export.dart';
import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/design_preset.dart';
import 'package:dualcard/core/pdf_writer.dart';
import 'package:dualcard/ui/card_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Future<Uint8List> solidPng(int width, int height, Color color) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = color,
  );
  final ui.Image image = await recorder.endRecording().toImage(width, height);
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await DesignPresets.load();
  });

  test('파일 이름에서 쓸 수 없는 글자를 지운다', () {
    expect(safeCardFileName('홍길동'), '홍길동');
    expect(safeCardFileName('홍길동 / (주)예시테크'), '홍길동 (주)예시테크');
    expect(safeCardFileName('a:b*c?d"e<f>g|h'), 'a b c d e f g h');
    expect(safeCardFileName('   '), ExportSpec.fallbackName);
    expect(safeCardFileName('.../..'), ExportSpec.fallbackName);
    expect(safeCardFileName('가' * 60).length, 40);
  });

  test('파일 이름 규칙: 면 이름을 붙인다', () {
    expect(
      exportFileName('홍길동', side: '앞면', extension: 'png'),
      '홍길동-앞면.png',
    );
    expect(exportFileName('홍길동', extension: 'pdf'), '홍길동.pdf');
    expect(
      exportFileName('홍길동/부캐', side: '뒷면', extension: 'png'),
      '홍길동 부캐-뒷면.png',
    );
  });

  test('크기 표기와 내보내기 규격', () {
    expect(ExportSpec.widthPx, 1075);
    expect(ExportSpec.heightPx, 650);
    expect(ExportSpec.pageWidthMm, 97);
    expect(ExportSpec.pageHeightMm, 61);
    expect(formatBytes(512), '512바이트');
    expect(formatBytes(46_900), '45.8KB');
  });

  testWidgets('미리보기를 1075×650 PNG로 뜨고 배경색이 같다', (WidgetTester tester) async {
    final GlobalKey key = GlobalKey();
    final CardProfile profile = CardProfile(
      id: 'p',
      fields: const <String, String>{
        'name': '홍길동',
        'org': '(주)예시테크',
        'title': '제품팀 리더',
        'email': 'gildong@example.com',
        'phone': '010-0000-0000',
        'designPreset': 'photo',
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: CardPreview(profile: profile, width: 340),
          ),
        ),
      ),
    );

    late Uint8List png;
    await tester.runAsync(() async {
      png = await captureCardPng(key);
    });

    final img.Image? decoded = img.decodePng(png);
    expect(decoded, isNotNull);
    expect(decoded!.width, 1075);
    expect(decoded.height, 650);

    final DesignPreset design = DesignPresets.byId('photo')!;
    // 글자·테두리가 없는 오른쪽 빈 자리를 본다(모서리는 둥근 모서리라 투명하다).
    final img.Pixel corner = decoded.getPixel(1000, 300);
    final Color background = design.backgroundColor;
    expect(corner.r.round(), (background.r * 255).round());
    expect(corner.g.round(), (background.g * 255).round());
    expect(corner.b.round(), (background.b * 255).round());

    // 파일을 남겨 바이트 크기를 확인한다(레포에 넣지 않는다).
    // ignore: avoid_print
    print('preview PNG: ${decoded.width}×${decoded.height}, ${png.length} bytes');
  });

  testWidgets('인쇄 시트는 97×61mm(1146×721)이고 테두리에 안내선이 없다', (WidgetTester tester) async {
    final Uint8List card = await tester.runAsync(
      () => solidPng(1075, 650, const Color(0xFF0B1220)),
    ) as Uint8List;
    final Uint8List sheet = await tester.runAsync(
      () => composePrintSheetPng(
        card,
        background: const Color(0xFF0B1220),
        markColor: const Color(0xFFF8FAFC),
      ),
    ) as Uint8List;

    final img.Image? decoded = img.decodePng(sheet);
    expect(decoded!.width, 1146);
    expect(decoded.height, 721);

    // 모서리는 재단 여백(배경)이다. 파란 재단선이 없다.
    final img.Pixel corner = decoded.getPixel(2, 2);
    expect(corner.b.round(), 32);
    // ignore: avoid_print
    print('print sheet: ${decoded.width}×${decoded.height}, ${sheet.length} bytes');
  });

  testWidgets('PDF는 2페이지, 97×61mm, JPEG 2장', (WidgetTester tester) async {
    final Uint8List front = await tester.runAsync(
      () async => composePrintSheetPng(
        await solidPng(1075, 650, const Color(0xFF0BF0F0)),
        background: const Color(0xFF0B1220),
        markColor: const Color(0xFFF8FAFC),
      ),
    ) as Uint8List;
    final Uint8List back = await tester.runAsync(
      () async => composePrintSheetPng(
        await solidPng(1075, 650, const Color(0xFFF0F0F0)),
        background: const Color(0xFF0B1220),
        markColor: const Color(0xFFF8FAFC),
      ),
    ) as Uint8List;

    final Uint8List pdf = buildPrintPdf(front, back);
    final String text = String.fromCharCodes(pdf);

    expect(text.startsWith('%PDF-1.4'), isTrue);
    expect(pdfPageCount(pdf), 2);
    // 97mm = 274.96pt, 61mm = 172.91pt
    expect(text.contains('/MediaBox [0 0 274.96 172.91]'), isTrue);
    expect(RegExp(r'/DCTDecode').allMatches(text).length, 2);
    expect(text.contains('%%EOF'), isTrue);
    // xref 오프셋이 모두 10자리다.
    expect(RegExp(r'startxref\n\d+\n%%EOF').hasMatch(text), isTrue);
    // ignore: avoid_print
    print('PDF: ${pdf.length} bytes, pages=${pdfPageCount(pdf)}');
  });
}
