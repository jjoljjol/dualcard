import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as img;

import 'pdf_writer.dart';

/// 내보내기 규격. 웹(`docs/design.js`)과 같은 값을 쓴다.
///
/// 명함 91×55mm 를 300dpi 근사로 옮기면 1075×650px 이다. PDF 페이지는
/// 재단 여백 3mm를 더한 97×61mm 이고, 그 위에 같은 그림을 얹는다.
class ExportSpec {
  const ExportSpec._();

  /// 화면 미리보기 기준 폭. 이 폭에서 카드 모양이 정해진다.
  static const double previewWidth = 340;

  /// 저장 PNG 크기(91×55mm, 300dpi 근사).
  static const int widthPx = 1075;
  static const int heightPx = 650;

  /// 인쇄 시트(97×61mm) 이미지 크기와 재단 여백(3mm ≈ 35px).
  static const int sheetWidthPx = 1146;
  static const int sheetHeightPx = 721;
  static const int bleedPx = 35;

  /// PDF 페이지 크기(mm).
  static const double pageWidthMm = 97;
  static const double pageHeightMm = 61;

  /// 기본 파일 이름.
  static const String fallbackName = '내명함';
}

/// 파일 이름에 쓸 수 없는 글자를 지운다.
///
/// 이름이 비면 [ExportSpec.fallbackName] 을 쓴다. 한글·영문·숫자는 그대로 둔다.
String safeCardFileName(String name) {
  final String cleaned = name
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'^[.\s]+|[.\s]+$'), '');
  if (cleaned.isEmpty) return ExportSpec.fallbackName;
  return cleaned.length > 40 ? cleaned.substring(0, 40).trim() : cleaned;
}

/// 저장 파일 이름. 예: `홍길동-앞면.png`, `홍길동.pdf`.
String exportFileName(String cardName, {String? side, required String extension}) {
  final String base = safeCardFileName(cardName);
  final String suffix = side == null ? '' : '-$side';
  return '$base$suffix.$extension';
}

/// 화면에 보여줄 파일 크기 한 줄. 예: `45.8KB`.
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes바이트';
  final double kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)}KB';
  return '${(kb / 1024).toStringAsFixed(1)}MB';
}

/// 화면에 보이는 카드(RepaintBoundary)를 PNG로 뜨다.
///
/// 미리보기와 똑같은 그림이 나온다. 비율은 [widthPx] 에 맞춘다.
/// 안내선은 경계 바깥에 그리므로 파일에 들어가지 않는다.
Future<Uint8List> captureCardPng(
  GlobalKey boundaryKey, {
  int widthPx = ExportSpec.widthPx,
}) async {
  final RenderObject? renderObject =
      boundaryKey.currentContext?.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) {
    throw StateError('카드를 아직 다 그리지 못했습니다. 잠시 뒤 다시 눌러주세요.');
  }
  final double ratio = widthPx / renderObject.size.width;
  final ui.Image image = await renderObject.toImage(pixelRatio: ratio);
  try {
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (data == null) {
      throw StateError('PNG를 만들지 못했습니다.');
    }
    return data.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

/// 인쇄 시트(97×61mm)를 만든다.
///
/// 카드 그림 둘레를 배경색으로 채우고 네 모서리에 재단 표시를 긋는다.
/// 화면 안내선(재단·안전 여백 점선)은 여기에 그리지 않는다.
Future<Uint8List> composePrintSheetPng(
  Uint8List cardPng, {
  required Color background,
  required Color markColor,
  bool marks = true,
}) async {
  final ui.Image card = await decodePngImage(cardPng);
  final double width = ExportSpec.sheetWidthPx.toDouble();
  final double height = ExportSpec.sheetHeightPx.toDouble();
  final double bleed = ExportSpec.bleedPx.toDouble();
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  try {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = background,
    );
    canvas.drawImage(card, Offset(bleed, bleed), Paint());
    if (marks) {
      final Paint paint = Paint()
        ..color = markColor
        ..strokeWidth = 1;
      const double arm = 18;
      final double right = bleed + ExportSpec.widthPx;
      final double bottom = bleed + ExportSpec.heightPx;
      canvas.drawLine(Offset(bleed - arm, bleed), Offset(bleed, bleed), paint);
      canvas.drawLine(Offset(bleed, bleed - arm), Offset(bleed, bleed), paint);
      canvas.drawLine(Offset(right, bleed), Offset(right + arm, bleed), paint);
      canvas.drawLine(Offset(right, bleed - arm), Offset(right, bleed), paint);
      canvas.drawLine(Offset(bleed - arm, bottom), Offset(bleed, bottom), paint);
      canvas.drawLine(Offset(bleed, bottom), Offset(bleed, bottom + arm), paint);
      canvas.drawLine(Offset(right, bottom), Offset(right + arm, bottom), paint);
      canvas.drawLine(Offset(right, bottom), Offset(right, bottom + arm), paint);
    }
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(
      ExportSpec.sheetWidthPx,
      ExportSpec.sheetHeightPx,
    );
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (data == null) {
        throw StateError('인쇄 시트를 만들지 못했습니다.');
      }
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
      picture.dispose();
    }
  } finally {
    card.dispose();
  }
}

/// 앞·뒤 인쇄 시트 PNG → 2페이지 PDF(97×61mm).
Uint8List buildPrintPdf(Uint8List frontSheetPng, Uint8List backSheetPng) {
  return buildCardPdf(<PdfPageImage>[
    _pdfPage(frontSheetPng),
    _pdfPage(backSheetPng),
  ]);
}

PdfPageImage _pdfPage(Uint8List sheetPng) {
  final img.Image? decoded = img.decodePng(sheetPng);
  if (decoded == null) {
    throw StateError('인쇄 시트를 읽지 못했습니다.');
  }
  final Uint8List jpeg = Uint8List.fromList(img.encodeJpg(decoded, quality: 95));
  return PdfPageImage(
    jpeg: jpeg,
    pixelWidth: decoded.width,
    pixelHeight: decoded.height,
    widthMm: ExportSpec.pageWidthMm,
    heightMm: ExportSpec.pageHeightMm,
  );
}

/// PNG 바이트를 [ui.Image] 로 푼다.
Future<ui.Image> decodePngImage(Uint8List bytes) async {
  final ui.Codec codec = await ui.instantiateImageCodec(bytes);
  final ui.FrameInfo frame = await codec.getNextFrame();
  return frame.image;
}
