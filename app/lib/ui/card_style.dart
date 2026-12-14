import 'package:flutter/material.dart';

/// 명함 카드의 디자인 값.
///
/// 새 디자인 체계를 만들지 않는다. 공개 웹카드(`docs/c.html`)의 색과 글자 비율을
/// 그대로 옮겨, 목록 축소판과 웹 명함이 같은 모양이 되게 한다.
/// 값을 바꾸면 `docs/c.html` · `docs/index.html` 의 카드 CSS도 함께 본다.
class CardStyle {
  const CardStyle._();

  /// 실제 명함 비율: 가로 91mm × 세로 55mm.
  static const double widthMm = 91;
  static const double heightMm = 55;
  static const double aspectRatio = widthMm / heightMm;

  /// 축소판 기준 폭(px). 이 폭에서 아래 값들을 그대로 쓰고, 실제 폭에 맞춰 비례해 줄인다.
  static const double referenceWidth = 200;

  // `docs/c.html` 의 :root 값과 같다.
  static const Color ink = Color(0xFF17202B);
  static const Color muted = Color(0xFF5B6B7C);
  static const Color role = Color(0xFF334155);
  static const Color accent = Color(0xFF2563EB);
  static const Color line = Color(0xFFD9E1EA);
  static const Color surface = Color(0xFFFFFFFF);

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
}
