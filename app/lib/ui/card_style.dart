import 'package:flutter/material.dart';

import '../core/card_identity.dart';

/// 명함 카드의 디자인 값.
///
/// 새 디자인 체계를 만들지 않는다. 값의 정본은 `docs/card-identity.json` 이고
/// (`app/lib/core/card_identity.dart` 가 그 사본), 공개 웹카드(`docs/c.html`)와
/// 같은 색·비율을 쓴다. 그래서 목록 축소판과 웹 명함이 같은 모양이 된다.
class CardStyle {
  const CardStyle._();

  /// 실제 명함 비율: 가로 91mm × 세로 55mm.
  static const double widthMm = cardWidthMm * 1.0;
  static const double heightMm = cardHeightMm * 1.0;
  static const double aspectRatio = widthMm / heightMm;

  /// 축소판 기준 폭(px). 이 폭에서 아래 값들을 그대로 쓰고, 실제 폭에 맞춰 비례해 줄인다.
  static const double referenceWidth = 200;

  /// `docs/card-identity.json` 의 brand 값과 같다.
  static const Color ink = _hex(brandInk);
  static const Color muted = _hex(brandMuted);
  static const Color role = _hex('#334155');
  static const Color line = _hex(brandLine);
  static const Color surface = _hex(brandPaper);

  // 200px 폭 기준 크기.
  static const double padding = 12;
  static const double radius = 12;
  static const double nameSize = 15;
  static const double englishSize = 8;
  static const double roleSize = 8.5;
  static const double introSize = 7.5;
  static const double contactSize = 7.5;
  static const double logoMaxHeight = 20;

  /// 폭에 맞춘 배율. 목록 카드도, 상세 화면 축소판도 이 배율만 쓴다.
  static double scaleFor(double width) => width / referenceWidth;

  /// 명함 대표색. 형식이 틀리면 기본 CI 색으로 되돌린다(`brandColorOf`).
  static Color colorOf(String? brandColor) => _hex(brandColorOf(brandColor));

  static Color _hex(String value) =>
      Color(0xFF000000 | int.parse(value.replaceFirst('#', ''), radix: 16));
}
