import 'package:flutter/material.dart';

import '../core/card_profile.dart';
import 'notice.dart';

/// 명함 한 장 편집. 저장을 누르면 바뀐 명함을 돌려준다.
class EditPage extends StatefulWidget {
  const EditPage({super.key, required this.profile, this.isNew = false});

  final CardProfile profile;
  final bool isNew;

  @override
  State<EditPage> createState() => _EditPageState();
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
        '누구나 열 수 있는 공개 이미지 주소만 쓰세요. 권장 120×40px. '
        '이미지가 막혀도 이름·연락처는 텍스트로 남습니다.',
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

  @override
  void dispose() {
    for (final TextEditingController controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    final name = _controllers['name']!.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('이름을 넣어주세요. 이름은 명함의 필수 항목입니다.')),
      );
      return;
    }
    final fields = <String, String>{
      for (final _FieldSpec spec in _fields)
        if (_controllers[spec.key]!.text.trim().isNotEmpty)
          spec.key: _controllers[spec.key]!.text.trim(),
    };
    Navigator.of(
      context,
    ).pop(CardProfile(id: widget.profile.id, fields: fields));
  }

  @override
  Widget build(BuildContext context) {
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
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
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
        ],
      ),
    );
  }
}
