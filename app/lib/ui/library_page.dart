import 'package:flutter/material.dart';

import '../core/app_info.dart';
import '../core/card_profile.dart';
import '../core/clipboard_signature.dart';
import '../core/signature_builder.dart';
import '../data/profile_store.dart';
import 'backup_page.dart';
import 'card_preview.dart';
import 'design_page.dart';
import 'edit_page.dart';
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

  /// 명함 카드에서 「디자인 만들기」를 누르면 디자인 화면을 연다.
  /// 고른 디자인 값은 프로필 JSON에 저장되어 목록 카드와 웹 명함에 그대로 보인다.
  Future<void> _openDesign(BuildContext context, CardProfile profile) async {
    final outcome = await Navigator.of(context).push<DesignOutcome>(
      MaterialPageRoute<DesignOutcome>(
        builder: (_) => DesignPage(profile: profile),
      ),
    );
    if (outcome == null) return;
    final updated = outcome.profile;
    final profiles = library.profiles
        .map((CardProfile p) => p.id == updated.id ? updated : p)
        .toList(growable: false);
    await onChanged(library.copyWith(profiles: profiles, activeId: updated.id));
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
    // Android 15·16 edge-to-edge: 시스템 내비게이션 바 뒤까지 그려지므로
    // 목록 아래 여백에 내비게이션 바 인셋을 더한다.
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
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
        padding: EdgeInsets.fromLTRB(16, 16, 16, 96 + bottomInset),
        children: <Widget>[
          const NoticeBox(
            text:
                '명함은 이 기기에만 저장됩니다. 서버와 계정이 없습니다.\n'
                '옮길 때는 JSON 내보내기·가져오기를 쓰세요.',
          ),
          const SizedBox(height: 16),
          if (library.profiles.isEmpty)
            const EmptyCardsNotice()
          else
            for (final CardProfile profile in library.profiles) ...<Widget>[
              _ProfileCard(
                profile: profile,
                onTap: () => _openShare(context, profile),
                onEdit: () => _openEditor(context, profile),
                onDesign: () => _openDesign(context, profile),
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
    required this.onDesign,
    required this.onShare,
    required this.onCopySignature,
    required this.onDelete,
  });

  final CardProfile profile;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDesign;
  final VoidCallback onShare;
  final VoidCallback onCopySignature;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // 생성한 명함 모습 그대로(91:55) 축소해 보여준다.
                  Expanded(
                    child: LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints limits) =>
                          CardPreview(profile: profile, width: limits.maxWidth),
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
                        case 'design':
                          onDesign();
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
                          PopupMenuItem<String>(
                            value: 'design',
                            child: Text('디자인 만들기'),
                          ),
                          PopupMenuItem<String>(value: 'edit', child: Text('편집')),
                          PopupMenuItem<String>(value: 'delete', child: Text('삭제')),
                        ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // 카드 아래에는 이름·역할만 짧게 붙인다. 상세 정보는 카드를 눌러 연 상세 화면에 있다.
              Text(
                profile.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              if (profile.roleLine.isNotEmpty)
                Text(
                  profile.roleLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onDesign,
                  icon: const Icon(Icons.palette_outlined, size: 18),
                  label: const Text('디자인 만들기'),
                ),
              ),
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
      ),
    );
  }
}
