import 'package:flutter/material.dart';

import '../core/app_info.dart';
import '../core/card_profile.dart';
import '../core/clipboard_signature.dart';
import '../core/signature_builder.dart';
import '../data/profile_store.dart';
import 'backup_page.dart';
import 'edit_page.dart';
import 'logo_view.dart';
import 'notice.dart';
import 'share_page.dart';

/// 명함 목록. 본캐·부캐처럼 여러 장을 나눠 관리한다.
class LibraryPage extends StatelessWidget {
  const LibraryPage({
    super.key,
    required this.library,
    required this.onChanged,
  });

  final ProfileLibrary library;
  final Future<void> Function(ProfileLibrary) onChanged;

  static String newId() => 'p-${DateTime.now().microsecondsSinceEpoch}';

  Future<void> _addProfile(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final draft = CardProfile(
      id: newId(),
      fields: <String, String>{'label': '새 명함'},
    );
    final outcome = await Navigator.of(context).push<EditOutcome>(
      MaterialPageRoute<EditOutcome>(
        builder: (_) => EditPage(profile: draft, isNew: true),
      ),
    );
    if (outcome == null) return;
    final created = outcome.profile;
    await onChanged(
      library.copyWith(
        profiles: <CardProfile>[...library.profiles, created],
        activeId: created.id,
      ),
    );
    _showOutcome(messenger, outcome);
  }

  Future<void> _openEditor(BuildContext context, CardProfile profile) async {
    final messenger = ScaffoldMessenger.of(context);
    final outcome = await Navigator.of(context).push<EditOutcome>(
      MaterialPageRoute<EditOutcome>(
        builder: (_) => EditPage(profile: profile),
      ),
    );
    if (outcome == null) return;
    final updated = outcome.profile;
    final profiles = library.profiles
        .map((CardProfile p) => p.id == updated.id ? updated : p)
        .toList(growable: false);
    await onChanged(library.copyWith(profiles: profiles, activeId: updated.id));
    _showOutcome(messenger, outcome);
  }

  /// 저장 직후 서명을 복사했다면 그 결과를 목록 화면에서 알려 준다.
  void _showOutcome(ScaffoldMessengerState messenger, EditOutcome outcome) {
    final message = outcome.message;
    if (message == null) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  /// 목록에서 바로 QR 포함 서명을 복사한다. 편집 화면을 거치지 않는다.
  Future<void> _copySignature(BuildContext context, CardProfile profile) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await copySignatureWithFallback(profile);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          signatureCopyMessage(
            result,
            overBudget: isSignatureOverBudget(buildSignatureHtml(profile)),
          ),
        ),
      ),
    );
  }

  Future<void> _openShare(BuildContext context, CardProfile profile) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => SharePage(profile: profile)),
    );
  }

  Future<void> _openBackup(BuildContext context) async {
    final restored = await Navigator.of(context).push<ProfileLibrary>(
      MaterialPageRoute<ProfileLibrary>(
        builder: (_) => BackupPage(library: library),
      ),
    );
    if (restored != null) await onChanged(restored);
  }

  Future<void> _delete(BuildContext context, CardProfile profile) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!library.canDelete) {
      messenger.showSnackBar(
        const SnackBar(content: Text('명함이 하나뿐이라 삭제할 수 없습니다.')),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('명함 삭제'),
        content: Text(
          '「${profile.displayName}」 명함을 삭제할까요?\n'
          '이 기기에서만 지워집니다. 이미 공유한 웹카드 링크는 그대로 남습니다.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final profiles = library.profiles
        .where((CardProfile p) => p.id != profile.id)
        .toList(growable: false);
    await onChanged(
      library.copyWith(profiles: profiles, activeId: profiles.first.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(appDisplayName),
        actions: <Widget>[
          IconButton(
            tooltip: 'JSON 내보내기 · 가져오기',
            onPressed: () => _openBackup(context),
            icon: const Icon(Icons.import_export),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addProfile(context),
        icon: const Icon(Icons.add),
        label: const Text('명함 추가'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: <Widget>[
          const NoticeBox(
            text:
                '명함은 이 기기에만 저장됩니다. 서버와 계정이 없습니다.\n'
                '옮길 때는 JSON 내보내기·가져오기를 쓰세요.',
          ),
          const SizedBox(height: 16),
          for (final CardProfile profile in library.profiles) ...<Widget>[
            _ProfileCard(
              profile: profile,
              onTap: () => _openShare(context, profile),
              onEdit: () => _openEditor(context, profile),
              onShare: () => _openShare(context, profile),
              onCopySignature: () => _copySignature(context, profile),
              onDelete: () => _delete(context, profile),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.onTap,
    required this.onEdit,
    required this.onShare,
    required this.onCopySignature,
    required this.onDelete,
  });

  final CardProfile profile;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onCopySignature;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contacts = <String>[
      if (profile.email.isNotEmpty) profile.email,
      if (profile.phone.isNotEmpty) profile.phone,
    ].join(' · ');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // 로고가 있으면 아바타 대신 로고를 보여준다. 로고가 없으면 지금처럼 글자.
              if (profile.logoImage.isNotEmpty || profile.logoThumb.isNotEmpty)
                LogoView(
                  dataUrl: profile.logoImage.isNotEmpty
                      ? profile.logoImage
                      : profile.logoThumb,
                  height: 40,
                  maxWidth: 84,
                )
              else
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text(
                    profile.displayName.substring(0, 1),
                    style: TextStyle(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          profile.displayName,
                          style: theme.textTheme.titleMedium,
                        ),
                        if (profile.label.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              profile.label,
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                      ],
                    ),
                    if (profile.roleLine.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(profile.roleLine, style: theme.textTheme.bodyMedium),
                    ],
                    if (contacts.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        contacts,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (!profile.hasName) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        '이름이 없습니다. 명함으로 공유하려면 이름을 넣어주세요.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: '명함 메뉴',
                onSelected: (String value) {
                  switch (value) {
                    case 'signature':
                      onCopySignature();
                    case 'share':
                      onShare();
                    case 'edit':
                      onEdit();
                    case 'delete':
                      onDelete();
                  }
                },
                itemBuilder: (BuildContext context) =>
                    const <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'signature',
                        child: Text('메일 서명 복사 (QR 포함)'),
                      ),
                      PopupMenuItem<String>(
                        value: 'share',
                        child: Text('공유 (QR·서명)'),
                      ),
                      PopupMenuItem<String>(value: 'edit', child: Text('편집')),
                      PopupMenuItem<String>(value: 'delete', child: Text('삭제')),
                    ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
