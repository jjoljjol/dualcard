import 'package:flutter/material.dart';

import '../core/card_profile.dart';
import '../core/design_preset.dart';
import 'card_preview.dart';
import 'notice.dart';

/// 명함 디자인 만들기(Android).
///
/// 프리셋 8종을 미리보기 썸네일로 고르고, 강조색 2개·정렬을 바꾼다. 앞·뒤 시안이 바로 바뀐다.
/// 저장하면 프로필 JSON에 `designPreset`·`designAccent`·`designAccent2`·`designAlign` 이 들어간다.
/// 키와 값은 웹(`docs/index.html`, `docs/design.js`)과 같다. 프리셋 정본은 `docs/design-presets.json`.
///
/// 이 화면은 미리보기·저장까지다. PNG·PDF 인쇄 파일은 웹에서 저장한다(다음 단계에서 앱으로 옮긴다).
class DesignPage extends StatefulWidget {
  const DesignPage({super.key, required this.profile});

  final CardProfile profile;

  @override
  State<DesignPage> createState() => _DesignPageState();
}

/// 디자인 화면이 돌려주는 값. 디자인 값을 넣은 명함이다.
class DesignOutcome {
  const DesignOutcome({required this.profile});

  final CardProfile profile;
}

/// 강조색 후보. 맨 앞의 빈 값은 "프리셋 색으로 되돌리기"다.
const List<String> _accentChoices = <String>[
  '',
  '#2563EB',
  '#0369A1',
  '#0F766E',
  '#C2410C',
  '#B45309',
  '#7C3AED',
  '#B91C1C',
  '#111827',
];

class _DesignPageState extends State<DesignPage> {
  late String _preset = DesignPresets.forProfile(widget.profile).id;
  late String _accent = widget.profile.value('designAccent');
  late String _accent2 = widget.profile.value('designAccent2');
  late String _align = widget.profile.value('designAlign');
  String _side = 'front';

  DesignPreset get _base =>
      DesignPresets.byId(_preset) ??
      DesignPresets.byId('minimal') ??
      DesignPresets.fallback;

  /// 지금 화면의 디자인 값(프리셋 + 바꾼 색·정렬).
  DesignPreset get _design => _base.copyWith(
    accent: _accent.isEmpty ? null : _accent,
    accent2: _accent2.isEmpty ? null : _accent2,
    align: _align.isEmpty ? null : _align,
  );

  /// 미리보기에 쓸 임시 명함. 원본 명함은 저장 전까지 바꾸지 않는다.
  CardProfile get _previewProfile => DesignPresets.withDesign(
    widget.profile,
    presetId: _preset,
    accent: _accent,
    accent2: _accent2,
    align: _align,
  );

  void _save() {
    Navigator.of(context).pop(
      DesignOutcome(
        profile: DesignPresets.withDesign(
          widget.profile,
          presetId: _preset,
          accent: _accent,
          accent2: _accent2,
          align: _align,
        ),
      ),
    );
  }

  void _choosePreset(String id) {
    setState(() {
      // 프리셋을 바꾸면 그 프리셋의 색·정렬을 쓴다. 따로 바꾼 색은 지운다.
      _preset = id;
      _accent = '';
      _accent2 = '';
      _align = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = _design;

    return Scaffold(
      appBar: AppBar(
        title: const Text('디자인 만들기'),
        actions: <Widget>[
          TextButton(
            onPressed: _save,
            child: const Text('저장', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: <Widget>[
          const NoticeBox(
            text:
                '웹과 같은 프리셋 값을 씁니다. 저장하면 목록 카드와 공유한 웹 명함에도 같은 디자인이 보입니다.',
          ),
          const SizedBox(height: 16),
          Text('스타일 8종', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 91 / 55,
            children: <Widget>[
              for (final DesignPreset preset in DesignPresets.presets)
                _PresetTile(
                  key: ValueKey<String>('preset-${preset.id}'),
                  preset: preset,
                  selected: preset.id == _base.id,
                  onTap: () => _choosePreset(preset.id),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(_side == 'back' ? '뒷면 시안' : '앞면 시안', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Center(
            child: _side == 'back'
                ? _BackPreview(
                    key: const ValueKey<String>('designBack'),
                    profile: _previewProfile,
                    design: design,
                    width: 340,
                  )
                : CardPreview(
                    key: const ValueKey<String>('designFront'),
                    profile: _previewProfile,
                    width: 340,
                  ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                key: const ValueKey<String>('designSide'),
                onPressed: () =>
                    setState(() => _side = _side == 'back' ? 'front' : 'back'),
                icon: const Icon(Icons.flip_to_back_outlined),
                label: Text(_side == 'back' ? '앞면 보기' : '뒷면 보기'),
              ),
              OutlinedButton.icon(
                key: const ValueKey<String>('designAlign'),
                onPressed: () => setState(
                  () => _align = design.isCentered ? 'left' : 'center',
                ),
                icon: const Icon(Icons.format_align_center),
                label: Text(design.isCentered ? '왼쪽 정렬' : '가운데 정렬'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('강조색', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          _Swatches(
            key: const ValueKey<String>('accentSwatches'),
            current: _accent.isEmpty ? design.accent : _accent,
            onPick: (String value) => setState(() => _accent = value),
          ),
          const SizedBox(height: 16),
          Text('두 번째 색', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          _Swatches(
            key: const ValueKey<String>('accent2Swatches'),
            current: _accent2.isEmpty ? design.accent2 : _accent2,
            onPick: (String value) => setState(() => _accent2 = value),
          ),
          const SizedBox(height: 20),
          Text(
            'PNG(1075×650)·PDF 인쇄 파일은 웹 「내명함만들기」의 디자인 화면에서 저장합니다. '
            '이 앱은 디자인을 고르고 저장하는 데까지입니다.',
            style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// 프리셋 하나를 작은 카드로 보여준다. 배경·강조색·정렬이 그대로 보인다.
class _PresetTile extends StatelessWidget {
  const _PresetTile({
    super.key,
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final DesignPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accentBar = Container(
      height: 3,
      width: 26,
      decoration: BoxDecoration(
        color: preset.accentColor,
        borderRadius: BorderRadius.circular(2),
      ),
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: preset.backgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? preset.accentColor : const Color(0xFFD9E1EA),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: preset.isCentered
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              preset.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: preset.inkColor,
                fontFamily: preset.font == 'serif' ? 'serif' : null,
              ),
            ),
            const Spacer(),
            accentBar,
          ],
        ),
      ),
    );
  }
}

/// 강조색 고르기. 첫 항목은 프리셋 색으로 되돌린다.
class _Swatches extends StatelessWidget {
  const _Swatches({super.key, required this.current, required this.onPick});

  final String current;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: <Widget>[
        for (final String choice in _accentChoices)
          Semantics(
            label: choice.isEmpty ? '프리셋 색' : choice,
            selected: choice.toLowerCase() == current.toLowerCase(),
            button: true,
            child: InkWell(
              onTap: () => onPick(choice),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: choice.isEmpty
                      ? Colors.white
                      : DesignPreset.parseHex(choice, Colors.grey),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: choice.toLowerCase() == current.toLowerCase()
                        ? const Color(0xFF2563EB)
                        : const Color(0xFFD9E1EA),
                    width: choice.toLowerCase() == current.toLowerCase() ? 3 : 1,
                  ),
                ),
                child: choice.isEmpty
                    ? const Icon(Icons.restart_alt, size: 18)
                    : const SizedBox.shrink(),
              ),
            ),
          ),
      ],
    );
  }
}

/// 뒷면 시안. 웹카드 QR 자리와 이름·연락처를 디자인 값으로 그린다.
class _BackPreview extends StatelessWidget {
  const _BackPreview({
    super.key,
    required this.profile,
    required this.design,
    required this.width,
  });

  final CardProfile profile;
  final DesignPreset design;
  final double width;

  @override
  Widget build(BuildContext context) {
    final lineColor = Color.lerp(design.inkColor, Colors.white, 0.86)!;
    final contacts = <String>[
      profile.phone,
      profile.email,
    ].where((String v) => v.isNotEmpty).join('  ·  ');

    return SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: 91 / 55,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: design.backgroundColor,
            border: Border.all(color: lineColor),
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: design.isCentered
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      profile.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: design.inkColor,
                        fontFamily: design.font == 'serif' ? 'serif' : null,
                      ),
                    ),
                    if (profile.roleLine.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          profile.roleLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: design.mutedColor,
                            fontFamily: design.font == 'serif' ? 'serif' : null,
                          ),
                        ),
                      ),
                    if (contacts.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          contacts,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            color: design.accentColor,
                            fontFamily: design.font == 'serif' ? 'serif' : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(color: design.accentColor, width: 2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'QR',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: design.accentColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '웹카드',
                    style: TextStyle(fontSize: 8, color: design.mutedColor),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
