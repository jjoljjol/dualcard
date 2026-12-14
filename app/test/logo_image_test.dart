import 'dart:typed_data';

import 'package:dualcard/core/logo_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// 로고처럼 단순한 그림. 압축이 잘 되어 결과가 작다.
Uint8List samplePng({int width = 1200, int height = 600, int channels = 3}) {
  final image = img.Image(width: width, height: height, numChannels: channels);
  img.fill(image, color: img.ColorRgb8(255, 255, 255));
  img.fillRect(
    image,
    x1: 10,
    y1: 10,
    x2: width - 10,
    y2: height - 10,
    color: img.ColorRgb8(37, 99, 235),
  );
  return img.encodePng(image);
}

void main() {
  test('큰 PNG를 긴 변 512px·200KB 이하 JPEG로 줄인다', () {
    final prepared = prepareLogo(samplePng());

    expect(prepared.imageDataUrl.startsWith('data:image/jpeg;base64,'), isTrue);
    expect(prepared.imageBytes, lessThanOrEqualTo(logoMaxBytes));

    final bytes = decodeDataUrl(prepared.imageDataUrl);
    expect(bytes, isNotNull);
    final decoded = img.decodeImage(bytes!)!;
    expect(decoded.width, logoMaxEdge);
    expect(decoded.height, logoMaxEdge ~/ 2);
  });

  test('공유 링크용 미리보기는 700자 이하 data URL이다', () {
    final prepared = prepareLogo(samplePng());
    expect(prepared.hasThumb, isTrue);
    expect(
      prepared.thumbDataUrl.length,
      lessThanOrEqualTo(logoThumbMaxDataUrlChars),
    );
    final decoded = img.decodeImage(decodeDataUrl(prepared.thumbDataUrl)!)!;
    expect(decoded.width, lessThanOrEqualTo(logoThumbMaxEdge));
  });

  test('미리보기를 상한에 맞추지 못해도 로고 보관은 실패하지 않는다', () {
    // 노이즈가 많은 이미지는 700자 안에 들어가지 않는다. 그때는 링크에 로고만 뺀다.
    final noisy = img.Image(width: 512, height: 512);
    for (var y = 0; y < noisy.height; y++) {
      for (var x = 0; x < noisy.width; x++) {
        noisy.setPixelRgb(x, y, (x * 7) % 256, (y * 13) % 256, (x * y) % 256);
      }
    }
    final prepared = prepareLogo(img.encodePng(noisy));
    expect(prepared.imageBytes, lessThanOrEqualTo(logoMaxBytes));
    expect(
      prepared.thumbDataUrl.isEmpty ||
          prepared.thumbDataUrl.length <= logoThumbMaxDataUrlChars,
      isTrue,
    );
  });

  test('투명 배경은 흰색으로 채운다', () {
    final transparent = img.Image(width: 300, height: 150, numChannels: 4);
    img.fill(transparent, color: img.ColorRgba8(0, 0, 0, 0));
    final prepared = prepareLogo(img.encodePng(transparent));

    final decoded = img.decodeImage(decodeDataUrl(prepared.imageDataUrl)!)!;
    final pixel = decoded.getPixel(5, 5);
    expect(pixel.r, greaterThan(240));
    expect(pixel.g, greaterThan(240));
    expect(pixel.b, greaterThan(240));
  });

  test('작은 이미지는 늘리지 않는다', () {
    final prepared = prepareLogo(samplePng(width: 80, height: 40));
    final decoded = img.decodeImage(decodeDataUrl(prepared.imageDataUrl)!)!;
    expect(decoded.width, 80);
    expect(decoded.height, 40);
  });

  test('이미지가 아닌 파일은 LogoImageError', () {
    expect(
      () => prepareLogo(Uint8List.fromList(<int>[1, 2, 3, 4, 5])),
      throwsA(isA<LogoImageError>()),
    );
    expect(() => prepareLogo(Uint8List(0)), throwsA(isA<LogoImageError>()));
  });

  test('decodeDataUrl은 JPEG·PNG data URL만 받는다', () {
    expect(decodeDataUrl('data:image/gif;base64,AAAA'), isNull);
    expect(decodeDataUrl('https://example.com/logo.png'), isNull);
    expect(decodeDataUrl('data:image/jpeg;base64,AAAA'), isNotNull);
    expect(decodeDataUrl('data:image/png;base64,AAAA'), isNotNull);
  });
}
