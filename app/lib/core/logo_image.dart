import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// 명함에 넣는 회사 로고 이미지의 크기 규칙.
///
/// 기기에 보관하는 원본은 긴 변 [logoMaxEdge]px·[logoMaxBytes]바이트 이하다.
/// 공유 링크(QR 포함)에 싣는 미리보기는 [logoThumbMaxDataUrlChars]자 이하로 묶어
/// QR 페이로드가 넘치지 않게 한다.
const int logoMaxEdge = 512;
const int logoMaxBytes = 200 * 1024;
const int logoThumbMaxEdge = 96;
const int logoThumbMaxDataUrlChars = 700;

/// 로고 이미지를 쓸 수 없을 때 던진다. `message`는 사용자에게 그대로 보여준다.
class LogoImageError implements Exception {
  const LogoImageError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 파일에서 만든 로고. 값은 `data:image/jpeg;base64,...` 형식이다.
class PreparedLogo {
  const PreparedLogo({
    required this.imageDataUrl,
    required this.thumbDataUrl,
    required this.imageBytes,
    required this.thumbBytes,
  });

  /// 기기 보관용(긴 변 512px 이하, 200KB 이하).
  final String imageDataUrl;

  /// 공유 링크용 작은 미리보기. 상한에 맞추지 못하면 빈 문자열이다(링크에 로고가 빠짐).
  final String thumbDataUrl;

  final int imageBytes;
  final int thumbBytes;

  bool get hasThumb => thumbDataUrl.isNotEmpty;
}

/// 선택한 이미지 파일(바이트) → 명함에 넣을 로고.
///
/// JPEG로 다시 인코딩한다. 투명 배경은 흰색으로 채운다(메일·웹 명함에서 깨지지 않게).
/// 읽을 수 없는 파일이면 [LogoImageError]를 던진다.
PreparedLogo prepareLogo(Uint8List raw) {
  if (raw.isEmpty) {
    throw const LogoImageError('이미지 파일이 비어 있습니다. 다른 파일을 골라주세요.');
  }
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(raw);
  } on Object {
    throw const LogoImageError('이미지를 읽을 수 없습니다. JPEG 또는 PNG 파일을 골라주세요.');
  }
  if (decoded == null || decoded.width == 0 || decoded.height == 0) {
    throw const LogoImageError('이미지를 읽을 수 없습니다. JPEG 또는 PNG 파일을 골라주세요.');
  }

  final flattened = _flattenOnWhite(decoded);
  final main = _resizeLongEdge(flattened, logoMaxEdge);

  final imageBytes = _encodeUnderLimit(main, logoMaxBytes);
  final imageUrl = _dataUrl(imageBytes);

  // 미리보기를 상한 안에 넣지 못해도 실패로 보지 않는다. 링크에 로고만 빠진다.
  final thumb = _encodeThumb(main);
  return PreparedLogo(
    imageDataUrl: imageUrl,
    thumbDataUrl: thumb?.dataUrl ?? '',
    imageBytes: imageBytes.length,
    thumbBytes: thumb?.bytes.length ?? 0,
  );
}

/// 투명 배경을 흰색으로 채운 3채널 이미지.
img.Image _flattenOnWhite(img.Image source) {
  if (!source.hasAlpha) return source.convert(numChannels: 3);
  final canvas = img.Image(
    width: source.width,
    height: source.height,
    numChannels: 4,
  );
  img.fill(canvas, color: img.ColorRgba8(255, 255, 255, 255));
  img.compositeImage(canvas, source);
  return canvas.convert(numChannels: 3);
}

/// 긴 변이 [maxEdge]를 넘지 않게 줄인다. 이미 작으면 그대로 둔다.
img.Image _resizeLongEdge(img.Image source, int maxEdge) {
  final longEdge = source.width >= source.height ? source.width : source.height;
  if (longEdge <= maxEdge) return source;
  final double scale = maxEdge / longEdge;
  return img.copyResize(
    source,
    width: (source.width * scale).round().clamp(1, maxEdge),
    height: (source.height * scale).round().clamp(1, maxEdge),
    interpolation: img.Interpolation.average,
  );
}

/// 품질을 낮춰 가며 [limit]바이트 이하 JPEG를 만든다.
Uint8List _encodeUnderLimit(img.Image source, int limit) {
  for (final int quality in <int>[85, 75, 65, 50, 40, 30, 20]) {
    final bytes = img.encodeJpg(source, quality: quality);
    if (bytes.length <= limit) return bytes;
  }
  // 512px·품질 20에서도 넘는 경우는 거의 없다. 마지막 수단으로 한 번 더 줄인다.
  final smaller = _resizeLongEdge(source, 256);
  for (final int quality in <int>[40, 30, 20]) {
    final bytes = img.encodeJpg(smaller, quality: quality);
    if (bytes.length <= limit) return bytes;
  }
  throw const LogoImageError('로고 이미지를 200KB 이하로 줄이지 못했습니다. 더 단순한 이미지를 써주세요.');
}

/// 공유 링크에 실을 작은 미리보기.
///
/// 한 가지 색이 많은 CI 로고는 PNG가 작다. PNG가 상한을 넘으면 JPEG로 낮쳐 본다.
/// 상한([logoThumbMaxDataUrlChars])을 지키지 못하면 null을 돌린다. 링크에 로고를
/// 넣지 않을 뿐, 명함 자체는 그대로 저장된다.
({Uint8List bytes, String dataUrl})? _encodeThumb(img.Image source) {
  for (final int edge in <int>[logoThumbMaxEdge, 72, 56, 40, 32, 24]) {
    final smaller = _resizeLongEdge(source, edge);
    final pngBytes = img.encodePng(smaller);
    final png = _dataUrl(pngBytes, mime: 'png');
    if (png.length <= logoThumbMaxDataUrlChars) {
      return (bytes: pngBytes, dataUrl: png);
    }
    for (final int quality in <int>[55, 45, 35, 25]) {
      final jpgBytes = img.encodeJpg(smaller, quality: quality);
      final jpg = _dataUrl(jpgBytes);
      if (jpg.length <= logoThumbMaxDataUrlChars) {
        return (bytes: jpgBytes, dataUrl: jpg);
      }
    }
  }
  return null;
}

String _dataUrl(Uint8List bytes, {String mime = 'jpeg'}) =>
    'data:image/$mime;base64,${base64Encode(bytes)}';

/// data URL → 이미지 바이트. JPEG·PNG 형식이 아니면 null.
Uint8List? decodeDataUrl(String value) {
  final text = value.trim();
  const List<String> prefixes = <String>[
    'data:image/jpeg;base64,',
    'data:image/png;base64,',
  ];
  for (final String prefix in prefixes) {
    if (!text.startsWith(prefix)) continue;
    try {
      return base64Decode(text.substring(prefix.length));
    } on FormatException {
      return null;
    }
  }
  return null;
}
