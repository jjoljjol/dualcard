import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'card_identity.dart';
import 'card_profile.dart';

/// 명함 디자인 프리셋 하나.
///
/// 값은 `docs/design-presets.json` 한 곳에서 온다. 웹(`docs/design.js`)도 같은 파일을 읽는다.
/// 그래서 앱 카드 미리보기와 웹 명함 시안이 같은 색·정렬을 쓴다.
class DesignPreset {
  const DesignPreset({
    required this.id,
    required this.name,
    required this.background,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.accent2,
    required this.font,
    required this.align,
    required this.paddingMm,
    required this.motif,
  });

  factory DesignPreset.fromJson(Map<String, dynamic> json) {
    String text(String key, String fallback) {
      final Object? value = json[key];
      return value is String && value.trim().isNotEmpty ? value.trim() : fallback;
    }

    return DesignPreset(
      id: text('id', 'minimal'),
      name: text('name', '미니멀'),
      background: text('background', '#FFFFFF'),
      ink: text('ink', '#17202B'),
      muted: text('muted', '#5B6B7C'),
      accent: text('accent', '#2563EB'),
      accent2: text('accent2', '#E8EEF7'),
      font: text('font', 'sans'),
      align: text('align', 'left'),
      paddingMm: (json['paddingMm'] as num?)?.toDouble() ?? 9,
      motif: text('motif', 'rule'),
    );
  }

  final String id;
  final String name;
  final String background;
  final String ink;
  final String muted;
  final String accent;
  final String accent2;

  /// `sans` 또는 `serif`.
  final String font;

  /// `left` 또는 `center`.
  final String align;
  final double paddingMm;
  final String motif;

  bool get isCentered => align == 'center';

  Color get backgroundColor => parseHex(background, Colors.white);
  Color get inkColor => parseHex(ink, const Color(0xFF17202B));
  Color get mutedColor => parseHex(muted, const Color(0xFF5B6B7C));
  Color get accentColor => parseHex(accent, const Color(0xFF2563EB));
  Color get accent2Color => parseHex(accent2, const Color(0xFFE8EEF7));

  /// 글자 색과 배경의 대비(1 이상). 4.5보다 작으면 인쇄에서 읽기 어렵다.
  double get contrastRatio {
    final double a = backgroundColor.computeLuminance();
    final double b = inkColor.computeLuminance();
    final double hi = a > b ? a : b;
    final double lo = a > b ? b : a;
    return (hi + 0.05) / (lo + 0.05);
  }

  DesignPreset copyWith({String? accent, String? accent2, String? align}) {
    return DesignPreset(
      id: id,
      name: name,
      background: background,
      ink: ink,
      muted: muted,
      accent: accent ?? this.accent,
      accent2: accent2 ?? this.accent2,
      font: font,
      align: align ?? this.align,
      paddingMm: paddingMm,
      motif: motif,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'background': background,
    'ink': ink,
    'muted': muted,
    'accent': accent,
    'accent2': accent2,
    'font': font,
    'align': align,
    'paddingMm': paddingMm,
    'motif': motif,
  };

  static Color parseHex(String value, Color fallback) {
    final String raw = value.replaceFirst('#', '').trim();
    if (raw.length != 6) return fallback;
    final int? parsed = int.tryParse(raw, radix: 16);
    if (parsed == null) return fallback;
    return Color(0xFF000000 | parsed);
  }
}

/// 프리셋 목록. 앱 시작 때 `assets/design_presets.json` 을 한 번 읽는다.
class DesignPresets {
  DesignPresets._();

  static const String assetPath = 'assets/design_presets.json';

  /// 프리셋 파일을 읽지 못했을 때 쓰는 기본값. 웹의 `minimal` 과 같은 값이다.
  static const DesignPreset fallback = DesignPreset(
    id: 'minimal',
    name: '미니멀',
    background: '#FFFFFF',
    ink: '#17202B',
    muted: '#5B6B7C',
    accent: '#2563EB',
    accent2: '#E8EEF7',
    font: 'sans',
    align: 'left',
    paddingMm: 9,
    motif: 'rule',
  );

  static List<DesignPreset> presets = <DesignPreset>[];
  static Map<String, DesignPreset> _byId = <String, DesignPreset>{};

  static bool get isLoaded => presets.isNotEmpty;

  static Future<void> load([AssetBundle? bundle]) async {
    final String raw = await (bundle ?? rootBundle).loadString(assetPath);
    parse(raw);
  }

  /// JSON 문자열로 프리셋을 채운다. 테스트와 `load` 가 함께 쓴다.
  static void parse(String raw) {
    final Object? data = jsonDecode(raw);
    if (data is! Map<String, dynamic>) return;
    final Object? list = data['presets'];
    if (list is! List) return;
    presets = list
        .whereType<Map<String, dynamic>>()
        .map(DesignPreset.fromJson)
        .toList(growable: false);
    _byId = <String, DesignPreset>{
      for (final DesignPreset p in presets) p.id: p,
    };
  }

  static DesignPreset? byId(String id) => _byId[id];

  /// 프로필에 저장된 디자인(프리셋·강조색 2개·정렬)을 적용한 값.
  ///
  /// 디자인 값을 저장하지 않은 명함은 `card-identity` 정본의 기본 카드 값
  /// (`spec/card-design-spec.md`)을 그대로 쓴다. 회사 대표색(`brandColor`)이
  /// 있으면 그 색을 강조색으로 쓴다(§4).
  static DesignPreset forProfile(CardProfile profile) {
    final String presetId = profile.value('designPreset');
    final String accent = profile.value('designAccent');
    final String accent2 = profile.value('designAccent2');
    final String align = profile.value('designAlign');
    final bool hasDesign = presetId.isNotEmpty ||
        accent.isNotEmpty ||
        accent2.isNotEmpty ||
        align.isNotEmpty;
    if (!hasDesign) {
      return DesignPreset(
        id: 'minimal',
        name: '미니멀',
        background: brandPaper,
        ink: brandInk,
        muted: brandMuted,
        accent: brandColorOf(profile.brandColor),
        accent2: brandSurface,
        font: 'sans',
        align: 'left',
        paddingMm: 9,
        motif: 'rule',
      );
    }
    final DesignPreset base =
        _byId[presetId] ?? _byId['minimal'] ?? fallback;
    return base.copyWith(
      accent: _validHex(accent) ? accent : null,
      accent2: _validHex(accent2) ? accent2 : null,
      align: align == 'center' || align == 'left' ? align : null,
    );
  }

  /// 디자인 값을 명함에 넣는다. 빈 값은 지운다.
  ///
  /// 저장 키는 웹(`docs/index.html`)과 같다: designPreset·designAccent·
  /// designAccent2·designAlign. 링크 짧은 키는 x·y·z·k다(`profile_codec.dart`).
  static CardProfile withDesign(
    CardProfile profile, {
    required String presetId,
    String accent = '',
    String accent2 = '',
    String align = '',
  }) {
    return profile
        .withField('designPreset', presetId)
        .withField('designAccent', accent)
        .withField('designAccent2', accent2)
        .withField('designAlign', align);
  }

  static bool _validHex(String value) =>
      RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value.trim());
}
