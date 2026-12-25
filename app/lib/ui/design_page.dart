import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/card_export.dart';
import '../core/card_files.dart';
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
/// 내보내기는 화면에 보이는 카드를 그대로 PNG(1075×650)로 뜨고, 재단 여백 3mm를 더한
/// 97×61mm 두 페이지 PDF(앞·뒤)를 만든다. 안내선은 화면에만 있고 파일에는 들어가지 않는다.
class DesignPage extends StatefulWidget {
  const DesignPage({super.key, required this.profile, this.sink});

  final CardProfile profile;

  /// 테스트에서 가짜 저장·공유 통로를 넣을 때 쓴다. 기본은 안드로이드 네이티브.
  final CardFileSink? sink;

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
  bool _busy = false;
  bool _showGuides = true;

  /// 화면 미리보기 경계. 이 경계를 PNG로 뜨면 저장 파일이 미리보기와 같아진다.
  /// 앞·뒤 두 경계를 함께 그린다. 한 장은 다른 장 아래에 깔려서 보이지 않는다.
  final GlobalKey _frontKey = GlobalKey(debugLabel: 'designFrontBoundary');
  final GlobalKey _backKey = GlobalKey(debugLabel: 'designBackBoundary');

  DesignPreset get _base =>
      DesignPresets.byId(_preset) ??
      DesignPresets.byId('minimal') ??
      DesignPresets.fallback;

  DesignPreset get _design => _base.copyWith(
    accent: _accent.isEmpty ? null : _accent,
    accent2: _accent2.isEmpty ? null : _accent2,
    align: _align.isEmpty ? null : _align,
  );

  CardProfile get _previewProfile => DesignPresets.withDesign(
    widget.profile,
    presetId: _preset,
    accent: _accent,
    accent2: _accent2,
    align: _align,
  );

  CardFileSink get _sink => widget.sink ?? const PlatformCardFileSink();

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
      _preset = id;
      _accent = '';
      _accent2 = '';
      _align = '';
    });
  }

  /// 한 번에 하나만 내보낸다. 버튼을 두 번 눌러도 파일이 겹치지 않는다.
  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 실패 문구. 네이티브 오류는 사람이 읽을 수 있는 문장으로 바꾼다.
  String _errorText(Object error) {
    if (error is PlatformException) {
      final String? message = error.message;
      if (message != null && message.trim().isNotEmpty) return message.trim();
      return '기기에서 파일을 다루지 못했습니다.';
    }
    if (error is MissingPluginException) {
      return '이 기기에서 파일 저장을 지원하지 않습니다.';
    }
    final String text = error.toString().replaceFirst('Exception: ', '');
    return text.trim().isEmpty ? '알 수 없는 이유로 실패했습니다.' : text;
  }

  /// 찍을 면의 미리보기를 PNG로 뜨다. 화면 전환을 기다리지 않는다.
  Future<Uint8List> _capture(bool back) =>
      captureCardPng(back ? _backKey : _frontKey);

  Future<Uint8List> _printSheet(Uint8List cardPng) {
    return composePrintSheetPng(
      cardPng,
      background: _design.backgroundColor,
      markColor: _design.inkColor,
    );
  }

  /// 지금 보이는 면을 PNG로 저장한다.
  Future<void> _exportPng() => _run(() async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool back = _side == 'back';
    try {
      final Uint8List png = await _capture(back);
      final String name = exportFileName(
        widget.profile.displayName,
        side: back ? '뒷면' : '앞면',
        extension: 'png',
      );
      await _sink.save(name: name, bytes: png, mimeType: 'image/png');
      messenger.showSnackBar(
        SnackBar(content: Text('저장했습니다. $name · ${formatBytes(png.length)}')),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('PNG를 저장하지 못했습니다. ${_errorText(error)}')),
      );
    }
  });

  /// 앞·뒤 2페이지 PDF를 저장한다.
  Future<void> _exportPdf() => _run(() async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      final Uint8List front = await _printSheet(await _capture(false));
      final Uint8List back = await _printSheet(await _capture(true));
      final Uint8List pdf = buildPrintPdf(front, back);
      final String name = exportFileName(
        widget.profile.displayName,
        extension: 'pdf',
      );
      await _sink.save(name: name, bytes: pdf, mimeType: 'application/pdf');
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '저장했습니다. $name · 앞·뒤 2페이지 · ${formatBytes(pdf.length)}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('PDF를 저장하지 못했습니다. ${_errorText(error)}')),
      );
    }
  });

  /// PNG 2장과 PDF를 저장한 뒤 공유 시트로 넘긴다.
  Future<void> _shareFiles() => _run(() async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      final Uint8List frontPng = await _capture(false);
      final Uint8List frontSheet = await _printSheet(frontPng);
      final Uint8List backPng = await _capture(true);
      final Uint8List backSheet = await _printSheet(backPng);
      final Uint8List pdf = buildPrintPdf(frontSheet, backSheet);
      final String base = safeCardFileName(widget.profile.displayName);
      final List<SavedCardFile> files = <SavedCardFile>[
        await _sink.save(
          name: '$base-앞면.png',
          bytes: frontPng,
          mimeType: 'image/png',
        ),
        await _sink.save(
          name: '$base-뒷면.png',
          bytes: backPng,
          mimeType: 'image/png',
        ),
        await _sink.save(
          name: '$base.pdf',
          bytes: pdf,
          mimeType: 'application/pdf',
        ),
      ];
      final bool opened = await _sink.share(
        uris: files.map((SavedCardFile f) => f.uri).toList(),
        mimeType: '*/*',
        subject: widget.profile.displayName,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            opened
                ? '공유할 앱을 고르세요. PNG 2장과 PDF 1장을 보냅니다.'
                : '공유할 앱을 찾지 못했습니다. 파일은 저장했으니 다운로드 폴더에서 보내세요.',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('공유하지 못했습니다. ${_errorText(error)}')),
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = _design;
    final bool back = _side == 'back';
    // Android 15·16 edge-to-edge: 목록 아래 여백에 내비게이션 바 인셋을 더한다.
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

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
        padding: EdgeInsets.fromLTRB(16, 12, 16, 40 + bottomInset),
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
          Text(back ? '뒷면 시안' : '앞면 시안', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Center(
            child: SizedBox(
              width: ExportSpec.previewWidth,
              child: Stack(
                children: <Widget>[
                  // 앞·뒤 모두 그린다. 아래에 깔린 한 장은 보이지 않지만 PNG로 뜨을 수 있다.
                  // 안내선은 경계 밖에 그리므로 저장 파일에는 들어가지 않는다.
                  if (back) ...<Widget>[
                    RepaintBoundary(
                      key: _backKey,
                      child: _BackPreview(
                        key: const ValueKey<String>('designBack'),
                        profile: _previewProfile,
                        design: design,
                        width: ExportSpec.previewWidth,
                      ),
                    ),
                    RepaintBoundary(
                      key: _frontKey,
                      child: CardPreview(
                        key: const ValueKey<String>('designFront'),
                        profile: _previewProfile,
                        width: ExportSpec.previewWidth,
                      ),
                    ),
                  ] else ...<Widget>[
                    RepaintBoundary(
                      key: _frontKey,
                      child: CardPreview(
                        key: const ValueKey<String>('designFront'),
                        profile: _previewProfile,
                        width: ExportSpec.previewWidth,
                      ),
                    ),
                    RepaintBoundary(
                      key: _backKey,
                      child: _BackPreview(
                        key: const ValueKey<String>('designBack'),
                        profile: _previewProfile,
                        design: design,
                        width: ExportSpec.previewWidth,
                      ),
                    ),
                  ],
                  if (_showGuides)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _CardGuidePainter(design: design),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          CheckboxListTile(
            key: const ValueKey<String>('designGuides'),
            value: _showGuides,
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (bool? value) =>
                setState(() => _showGuides = value ?? false),
            title: const Text('재단·안전 여백 보기'),
            subtitle: const Text('안내선은 화면에만 보이고 저장 파일에는 들어가지 않습니다.'),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                key: const ValueKey<String>('designSide'),
                onPressed: () =>
                    setState(() => _side = back ? 'front' : 'back'),
                icon: const Icon(Icons.flip_to_back_outlined),
                label: Text(back ? '앞면 보기' : '뒷면 보기'),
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
          Text('파일로 내보내기', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                key: const ValueKey<String>('designPng'),
                onPressed: _busy ? null : _exportPng,
                icon: const Icon(Icons.image_outlined),
                label: Text('PNG 저장 (${back ? '뒷면' : '앞면'})'),
              ),
              OutlinedButton.icon(
                key: const ValueKey<String>('designPdf'),
                onPressed: _busy ? null : _exportPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('PDF 저장 (앞·뒤)'),
              ),
              OutlinedButton.icon(
                key: const ValueKey<String>('designShare'),
                onPressed: _busy ? null : _shareFiles,
                icon: const Icon(Icons.share_outlined),
                label: const Text('공유'),
              ),
            ],
          ),
          if (_busy) ...<Widget>[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: 10),
          Text(
            '인쇄할 때는 이 파일을 인쇄소에 주세요. 실제 색·재단 결과는 인쇄소에 확인하세요.',
            style: theme.textTheme.bodySmall?.copyWith(
              height: 1.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'PNG는 91×55mm(300dpi 근사, 1075×650px) 한 면이고, PDF는 재단 여백 3mm를 더한 '
            '97×61mm 두 페이지(앞·뒤)입니다. 파일은 다운로드 폴더에 저장되고, 공유로 메일·메시지에 보낼 수 있습니다.',
            style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// 화면에서만 보는 재단·안전 여백 안내선.
///
/// 저장 경계(RepaintBoundary) 바깥에 그리므로 PNG·PDF에는 들어가지 않는다.
class _CardGuidePainter extends CustomPainter {
  const _CardGuidePainter({required this.design});

  final DesignPreset design;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint cut = Paint()
      ..color = const Color(0xFF2563EB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final Paint safe = Paint()
      ..color = const Color(0xFFDC2626)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    _dashedRect(canvas, Offset.zero & size, cut);
    final double inset = size.width * 4 / 91;
    _dashedRect(
      canvas,
      Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2),
      safe,
    );
  }

  void _dashedRect(Canvas canvas, Rect rect, Paint paint) {
    const double dash = 5;
    const double gap = 4;
    void line(Offset from, Offset to) {
      final double length = (to - from).distance;
      final Offset step = (to - from) / length;
      double travelled = 0;
      while (travelled < length) {
        final double end = (travelled + dash) < length ? travelled + dash : length;
        canvas.drawLine(from + step * travelled, from + step * end, paint);
        travelled = end + gap;
      }
    }

    line(rect.topLeft, rect.topRight);
    line(rect.topRight, rect.bottomRight);
    line(rect.bottomRight, rect.bottomLeft);
    line(rect.bottomLeft, rect.topLeft);
  }

  @override
  bool shouldRepaint(_CardGuidePainter oldDelegate) =>
      oldDelegate.design.background != design.background;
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
