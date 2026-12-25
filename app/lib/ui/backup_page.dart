import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/backup.dart';
import '../core/card_profile.dart';
import '../data/profile_store.dart';
import 'notice.dart';

/// v0 동기화. 서버가 없으므로 JSON을 손으로 옮긴다.
class BackupPage extends StatefulWidget {
  const BackupPage({super.key, required this.library});

  final ProfileLibrary library;

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  final TextEditingController _importController = TextEditingController();

  @override
  void dispose() {
    _importController.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('클립보드가 비어 있습니다.')));
      return;
    }
    setState(() => _importController.text = text);
  }

  Future<void> _import() async {
    final messenger = ScaffoldMessenger.of(context);
    final ({List<CardProfile>? profiles, String? activeId}) parsed;
    try {
      final result = importBackupJson(_importController.text);
      parsed = (profiles: result.profiles, activeId: result.activeId);
    } on FormatException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('JSON 가져오기'),
        content: Text(
          '이 기기의 명함 ${widget.library.profiles.length}장을 '
          '가져온 ${parsed.profiles!.length}장으로 바꿉니다.\n계속할까요?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('가져오기'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Navigator.of(context).pop(
      ProfileLibrary(profiles: parsed.profiles!, activeId: parsed.activeId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final json = exportBackupJson(
      widget.library.profiles,
      activeId: widget.library.activeId,
    );
    // Android 15·16 edge-to-edge: 목록 아래 여백에 내비게이션 바 인셋을 더한다.
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      appBar: AppBar(title: const Text('JSON 내보내기 · 가져오기')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 40 + bottomInset),
        children: <Widget>[
          const NoticeBox(
            text: 'v0는 서버 동기화가 없습니다. 내보낸 JSON을 다른 기기로 옮겨 붙여넣으면 명함이 복사됩니다.',
          ),
          const SizedBox(height: 20),
          Text('내보내기', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '명함 ${widget.library.profiles.length}장 · 백업 형식 v$backupVersion',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Container(
            height: 180,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                json,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: json));
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('백업 JSON을 복사했습니다. 메모 앱이나 메일에 붙여두세요.'),
                  ),
                );
              },
              icon: const Icon(Icons.copy),
              label: const Text('JSON 복사'),
            ),
          ),
          const SizedBox(height: 28),
          Text('가져오기', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('붙여넣은 JSON으로 이 기기의 명함을 바꿉니다.', style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          TextField(
            controller: _importController,
            maxLines: 8,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            decoration: const InputDecoration(
              hintText: '내보낸 JSON을 여기에 붙여넣으세요.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: _pasteFromClipboard,
                icon: const Icon(Icons.content_paste),
                label: const Text('클립보드에서 붙여넣기'),
              ),
              FilledButton.icon(
                onPressed: _import,
                icon: const Icon(Icons.download),
                label: const Text('가져오기'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
