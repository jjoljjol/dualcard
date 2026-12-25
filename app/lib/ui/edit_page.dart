import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/card_profile.dart';
import '../core/clipboard_signature.dart';
import '../core/logo_image.dart';
import '../core/signature_builder.dart';
import 'logo_view.dart';
import 'notice.dart';

/// 명함 한 장 편집. 저장을 누르면 바뀐 명함을 들려준다.
class EditPage extends StatefulWidget {
  const EditPage({super.key, required this.profile, this.isNew = false});

  final CardProfile profile;
  final bool isNew;

  @override
  State<EditPage> createState() => _EditPageState();
}

/// 편집 화면이 돌려주는 값. 저장한 명함과, 방금 복사한 서명 안내(있으면).
class EditOutcome {
  const EditOutcome({required this.profile, this.message});

  final CardProfile profile;
  final String? message;
}

class _FieldSpec {
  const _FieldSpec(
    this.key,
    this.label, {
    this.hint = '',
    this.helper = '',
    this.keyboardType,
    this.maxLines = 1,
    this.maxLength,
  });

  final String key;
  final String label;
  final String hint;
  final String helper;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? maxLength;
}

const List<_FieldSpec> _fields = <_FieldSpec>[
  _FieldSpec('label', '프로필 구분', hint: '예: 본캐 (회사), 부캐 (인디)'),
  _FieldSpec('name', '이름 *', hint: '홍길동'),
  _FieldSpec('englishName', '영문이름 (선택)', hint: 'Gildong Hong'),
  _FieldSpec('org', '소속', hint: '(주)예시테크'),
  _FieldSpec('title', '직함', hint: '제품팀 리더'),
  _FieldSpec(
    'email',
    '이메일',
    hint: 'gildong@example.com',
    keyboardType: TextInputType.emailAddress,
  ),
  _FieldSpec(
    'phone',
    '전화',
    hint: '010-0000-0000',
    keyboardType: TextInputType.phone,
  ),
  _FieldSpec(
    'website',
    '웹사이트',
    hint: 'https://example.com',
    keyboardType: TextInputType.url,
  ),
  _FieldSpec(
    'intro',
    '한 줄 소개',
    hint: '제품을 만듭니다.',
    maxLines: 3,
    maxLength: 120,
    helper: 'QR 링크가 300바이트를 넘으면 축약 프로필에서 이 값이 빠집니다.',
  ),
  _FieldSpec(
    'sns',
    'SNS 링크 (선택)',
    hint: 'https://example.com/@sample',
    keyboardType: TextInputType.url,
  ),
  _FieldSpec(
    'logoUrl',
    '로고 URL (선택)',
    hint: 'https://example.com/logo.png',
    keyboardType: TextInputType.url,
    helper:
        '이메일 서명에 넣을 로고입니다. 누구나 열 수 있는 공개 이미지 주소만 쓰세요. '
        '권장 120×40px. 이미지가 막혀도 이름·연락처는 텍스트로 남습니다.',
  ),
  _FieldSpec(
    'brandColor',
    '회사 대표색 (CI) (선택)',
    hint: '#2f6bff',
    helper:
        '6자리 16진수로 씁니다. 명함 앞면 띠와 서명 강조선 색입니다. '
        '비우면 기본 파랑(#2f6bff)입니다.',
  ),
];

class _EditPageState extends State<EditPage> {
  late final Map<String, TextEditingController> _controllers =
      <String, TextEditingController>{
        for (final _FieldSpec spec in _fields)
          spec.key: TextEditingController(text: widget.profile.value(spec.key)),
      };

  /// 고른 로고 이미지. 기기에만 보관하고 링크에는 넣지 않는다.
  late String _logoImage = widget.profile.logoImage;
  bool _logoBusy = false;

  @override
  void dispose() {
    for (final TextEditingController controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// 폼의 값을 명함으로 만든다. 이름이 없으면 안내하고 null.
  CardProfile? _buildProfile() {
    final name = _controllers['name']!.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('이름을 넣어주세요. 이름은 명함의 필수 항목입니다.')),
      );
      return null;
    }
    final fields = <String, String>{
      for (final _FieldSpec spec in _fields)
        if (_controllers[spec.key]!.text.trim().isNotEmpty)
          spec.key: _controllers[spec.key]!.text.trim(),
      if (_logoImage.isNotEmpty) 'logoImage': _logoImage,
    };
    return CardProfile(id: widget.profile.id, fields: fields);
  }

  void _save() {
    final profile = _buildProfile();
    if (profile == null) return;
    Navigator.of(context).pop(EditOutcome(profile: profile));
  }

  /// 저장하고, QR이 든 완성 서명을 바로 클립보드에 넣는다. 한 번의 복사로 끝난다.
  Future<void> _saveAndCopySignature() async {
    final profile = _buildProfile();
    if (profile == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final result = await copySignatureWithFallback(profile);
    if (!mounted) return;
    final message = signatureCopyMessage(
      result,
      overBudget: isSignatureOverBudget(buildSignatureHtml(profile)),
    );
    messenger.showSnackBar(SnackBar(content: Text(message)));
    Navigator.of(context).pop(EditOutcome(profile: profile, message: message));
  }

  /// 갤러리에서 이미지를 고르면 긴 변 512px·200KB 이하로 줄인다.
  Future<void> _pickLogo() async {
    final messenger = ScaffoldMessenger.of(context);
    final XFile? picked;
    try {
      // 큰 사진을 그대로 받으면 메모리를 많이 쓴다. 고를 때 한 번 줄여 받는다.
      picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
      );
    } on Object {
      messenger.showSnackBar(
        const SnackBar(content: Text('이미지를 열지 못했습니다. 기기 갤러리 권한을 확인해 주세요.')),
      );
      return;
    }
    if (picked == null) return;

    setState(() => _logoBusy = true);
    try {
      final prepared = prepareLogo(await picked.readAsBytes());
      if (!mounted) return;
      setState(() {
        _logoImage = prepared.imageDataUrl;
        _logoBusy = false;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '로고를 넣었습니다(${prepared.imageBytes ~/ 1024}KB). '
            '저장을 눌러야 명함에 반영됩니다.',
          ),
        ),
      );
    } on LogoImageError catch (error) {
      if (!mounted) return;
      setState(() => _logoBusy = false);
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } on Object {
      if (!mounted) return;
      setState(() => _logoBusy = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('로고를 넣지 못했습니다. 다른 이미지를 골라주세요.')),
      );
    }
  }

  void _clearLogo() {
    setState(() => _logoImage = '');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Android 15·16 edge-to-edge: 목록 아래 여백에 내비게이션 바 인셋을 더한다.
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? '명함 만들기' : '명함 편집'),
        actions: <Widget>[
          TextButton(
            onPressed: _save,
            child: const Text(
              '저장',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 40 + bottomInset),
        children: <Widget>[
          const NoticeBox(text: '이름만 필수입니다. 나머지 칸은 비워두면 서명·QR·연락처 파일에서 빠집니다.'),
          const SizedBox(height: 8),
          for (final _FieldSpec spec in _fields) ...<Widget>[
            const SizedBox(height: 12),
            TextField(
              controller: _controllers[spec.key],
              keyboardType: spec.keyboardType,
              maxLines: spec.maxLines,
              maxLength: spec.maxLength,
              textInputAction: spec.maxLines > 1
                  ? TextInputAction.newline
                  : TextInputAction.next,
              decoration: InputDecoration(
                labelText: spec.label,
                hintText: spec.hint,
                helperText: spec.helper.isEmpty ? null : spec.helper,
                helperMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text('회사 로고 (선택)', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (_logoImage.isNotEmpty) ...<Widget>[
                  Center(
                    child: LogoView(
                      dataUrl: _logoImage,
                      height: 80,
                      maxWidth: 240,
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else
                  Text(
                    '고른 로고가 없습니다. 로고 없이도 명함은 그대로 동작합니다.',
                    style: theme.textTheme.bodySmall,
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: _logoBusy ? null : _pickLogo,
                      icon: const Icon(Icons.image_outlined),
                      label: const Text('이미지 선택'),
                    ),
                    if (_logoImage.isNotEmpty)
                      TextButton.icon(
                        onPressed: _logoBusy ? null : _clearLogo,
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('로고 지우기'),
                      ),
                  ],
                ),
                if (_logoBusy) ...<Widget>[
                  const SizedBox(height: 10),
                  const LinearProgressIndicator(),
                ],
                const SizedBox(height: 8),
                Text(
                  'JPEG·PNG를 고르면 긴 변 512px·200KB 이하로 자동으로 줄여 저장합니다. '
                  '투명 배경은 흰색으로 채워집니다.\n'
                  '로고 이미지는 이 기기에만 보관되고 공유 웹카드 링크에는 넣지 않습니다(QR 예산). '
                  '이메일 서명에는 위의 「로고 URL」 공개 주소만 들어갑니다.',
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _logoBusy ? null : _saveAndCopySignature,
            icon: const Icon(Icons.mark_email_read_outlined),
            label: const Text('저장하고 메일 서명 복사 (QR 포함)'),
          ),
          const SizedBox(height: 8),
          Text(
            'QR까지 들어간 완성 서명을 클립보드에 넣습니다. 메일 서명 칸에 붙여넣기만 하면 됩니다. '
            '서식 복사가 막히는 기기에서는 HTML 코드로 대신 넣고 그 사실을 알려 줍니다.',
            style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}
