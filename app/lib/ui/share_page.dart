import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../core/card_identity.dart' show signatureQrDisplayPx;
import '../core/card_profile.dart';
import '../core/clipboard_signature.dart';
import '../core/profile_codec.dart';
import '../core/signature_builder.dart';
import '../core/vcard_builder.dart';
import 'logo_view.dart';
import 'notice.dart';

/// 공유 화면. QR 링크와 이메일 서명 두 가닥이다.
class SharePage extends StatefulWidget {
  const SharePage({super.key, required this.profile});

  final CardProfile profile;

  @override
  State<SharePage> createState() => _SharePageState();
}

/// QR로 만들 수 있는 최대 페이로드(바이트, 오류정정 M·버전 40 근처의 보수적 값).
const int _qrMaxPayloadBytes = 2331;

class _SharePageState extends State<SharePage> {
  bool _abbreviated = false;

  CardProfile get profile => widget.profile;

  String get _url => webcardUrlFor(profile, abbreviated: _abbreviated);

  Future<void> _copy(String text, String message) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  /// 서명(QR 포함)을 한 번에 복사한다. 무엇을 넣었는지·안 됐으면 이유를 알린다.
  Future<void> _copySignature() async {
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

  /// 공유 시트를 열지 못했을 때 쓰는 대체 문구: 연락처 내용 + 웹 명함 링크.
  String get _shareFallbackText => '${buildVCard(profile)}\n$_url';

  /// `.vcf` 파일을 만들어 Android 공유 시트로 보낸다.
  ///
  /// 받는 앱이 없거나 공유가 실패하면 텍스트와 웹 명함 링크를 클립보드에 넣는다.
  /// 실패해도 예외를 밖으로 던지지 않는다.
  Future<void> _shareVCard() async {
    final messenger = ScaffoldMessenger.of(context);
    final fileName = vCardFileName(profile);
    var shared = false;
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile.fromData(
              utf8.encode(buildVCard(profile)),
              mimeType: 'text/x-vcard',
              name: fileName,
            ),
          ],
          fileNameOverrides: <String>[fileName],
          subject: fileName,
        ),
      );
      shared = result.status != ShareResultStatus.unavailable;
    } catch (_) {
      shared = false;
    }
    if (shared) return;

    await Clipboard.setData(ClipboardData(text: _shareFallbackText));
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          '공유 시트를 열 수 없어 연락처 내용과 웹 명함 링크를 복사했습니다. 붙여넣어 보내세요.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('공유 · ${profile.displayName}'),
          bottom: const TabBar(
            tabs: <Widget>[
              Tab(text: 'QR 링크'),
              Tab(text: '이메일 서명'),
            ],
          ),
        ),
        body: TabBarView(
          children: <Widget>[
            _QrTab(
              url: _url,
              abbreviated: _abbreviated,
              profile: profile,
              onToggleAbbreviated: () =>
                  setState(() => _abbreviated = !_abbreviated),
              onCopyLink: () => _copy(_url, '웹카드 링크를 복사했습니다.'),
              onCopyShareText: () => _copy(
                '${<String>[profile.name, profile.org].where((String v) => v.isNotEmpty).join(' · ')}\n$_url',
                '공유 문구(첫 줄: 이름 · 소속)와 링크를 복사했습니다.',
              ),
              onShareVCard: _shareVCard,
              onCopyVCard: () =>
                  _copy(buildVCard(profile), '연락처(.vcf) 내용을 복사했습니다.'),
            ),
            _SignatureTab(
              profile: profile,
              onCopySignature: _copySignature,
              onCopyHtml: () =>
                  _copy(buildSignatureHtml(profile), '서명 HTML 코드를 복사했습니다.'),
              onCopyPlain: () =>
                  _copy(buildPlainSignature(profile), '텍스트 서명을 복사했습니다.'),
            ),
          ],
        ),
      ),
    );
  }
}

class _QrTab extends StatelessWidget {
  const _QrTab({
    required this.url,
    required this.abbreviated,
    required this.profile,
    required this.onToggleAbbreviated,
    required this.onCopyLink,
    required this.onCopyShareText,
    required this.onShareVCard,
    required this.onCopyVCard,
  });

  final String url;
  final bool abbreviated;
  final CardProfile profile;
  final VoidCallback onToggleAbbreviated;
  final VoidCallback onCopyLink;
  final VoidCallback onCopyShareText;
  final VoidCallback onShareVCard;
  final VoidCallback onCopyVCard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bytes = utf8Length(url);
    final overBudget = bytes > qrBudgetBytes;
    final tooLongForQr = bytes > _qrMaxPayloadBytes;
    // Android 15·16 edge-to-edge: 목록 아래 여백에 내비게이션 바 인셋을 더한다.
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 40 + bottomInset),
      children: <Widget>[
        const NoticeBox(
          tone: NoticeTone.warn,
          text:
              '링크를 받은 사람은 영원히 봅니다. 링크를 회수할 수 없습니다.\n'
              '전화번호나 소속이 바뀌면 새 링크를 만들어 다시 공유하세요. 옛 링크는 옛 정보를 계속 보여줍니다.',
        ),
        const SizedBox(height: 12),
        const NoticeBox(
          tone: NoticeTone.warn,
          text: 'QR과 NFC 태그는 인쇄한 뒤에는 내용을 바꿀 수 없습니다. 인쇄 전에 링크가 맞는지 확인하세요.',
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outlineVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          child: SelectableText(
            url,
            style: theme.textTheme.bodySmall?.copyWith(
              fontFamily: 'monospace',
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 14),
        ByteMeter(
          label: 'QR 페이로드 (목표 300바이트 이하, 오류정정 M)',
          used: bytes,
          budget: qrBudgetBytes,
        ),
        if (overBudget) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            '300바이트를 넘었습니다. 인쇄·현장 스캔이 어려워질 수 있습니다.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonal(
              onPressed: onToggleAbbreviated,
              child: Text(abbreviated ? '전체 프로필로 되돌리기' : '축약 프로필로 만들기'),
            ),
          ),
          if (abbreviated)
            Text(
              '축약 프로필입니다. 소개·SNS·로고·영문이름·웹사이트가 빠지고 이름·소속·직함·이메일·전화만 담깁니다.',
              style: theme.textTheme.bodySmall,
            ),
        ],
        const SizedBox(height: 20),
        Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFD9E1EA)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: tooLongForQr
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      '링크가 너무 길어 QR을 만들 수 없습니다.\n축약 프로필을 쓰거나 링크를 복사해 보내세요.',
                    ),
                  )
                : QrImageView(
                    data: url,
                    size: 220,
                    backgroundColor: Colors.white,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                    semanticsLabel: '웹 명함 QR 코드',
                  ),
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            FilledButton.icon(
              onPressed: onCopyLink,
              icon: const Icon(Icons.link),
              label: const Text('링크 복사'),
            ),
            OutlinedButton.icon(
              onPressed: onCopyShareText,
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('공유 문구 복사'),
            ),
            FilledButton.icon(
              onPressed: onShareVCard,
              icon: const Icon(Icons.contact_page_outlined),
              label: const Text('연락처 파일 공유(.vcf)'),
            ),
            OutlinedButton.icon(
              onPressed: onCopyVCard,
              icon: const Icon(Icons.content_copy),
              label: const Text('연락처 텍스트 복사'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '상대는 앱을 설치하지 않아도 됩니다. 링크를 열면 웹 명함이 보이고, 「연락처 추가」로 주소록에 저장할 수 있습니다.\n'
          '「연락처 파일 공유(.vcf)」는 연락처 파일을 공유 시트로 보냅니다. 받는 앱이 없으면 연락처 내용과 링크를 복사합니다.\n'
          '공유 문구 첫 줄은 「이름 · 소속」으로 나갑니다.\n'
          '기기에서 고른 사진 로고는 링크에 넣지 않습니다(QR 용량). 링크로 나가는 로고는 위 「로고 URL」 공개 주소뿐입니다.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _SignatureTab extends StatelessWidget {
  const _SignatureTab({
    required this.profile,
    required this.onCopySignature,
    required this.onCopyHtml,
    required this.onCopyPlain,
  });

  final CardProfile profile;
  final VoidCallback onCopySignature;
  final VoidCallback onCopyHtml;
  final VoidCallback onCopyPlain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final html = buildSignatureHtml(profile);
    final cardLink = webcardUrlFor(profile);
    final tooLongForQr = utf8Length(cardLink) > _qrMaxPayloadBytes;
    final overQrBudget = utf8Length(cardLink) > qrBudgetBytes;
    final bytes = signatureBytes(html);
    final over = isSignatureOverBudget(html);
    // Android 15·16 edge-to-edge: 목록 아래 여백에 내비게이션 바 인셋을 더한다.
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 40 + bottomInset),
      children: <Widget>[
        NoticeBox(
          tone: over ? NoticeTone.danger : NoticeTone.info,
          text: over
              ? '4,500바이트를 넘었습니다. 한 줄 소개를 줄이거나 로고·SNS를 빼보세요.'
              : '① 「메일 서명 복사」 → ② 메일 서명 칸에 붙여넣기. QR까지 한 번에 들어갑니다.',
        ),
        const SizedBox(height: 8),
        NoticeBox(
          tone: NoticeTone.warn,
          text:
              '메일 서명에 들어가는 QR 이미지는 공개 주소(api.qrserver.com)에서 불러옵니다. '
              '이 화면의 미리보기는 휴대폰에서 직접 그립니다. 메일이 이미지를 막으면 '
              'QR 대신 「명함 열기」 링크를 쓰세요. QR이 들어간 링크도 메일에 함께 답니다.'
              '${overQrBudget ? ' 이 링크는 300바이트를 넘습니다. QR은 그대로 스캔되지만, 인쇄용은 「QR 링크」 탭의 축약 링크를 쓰세요.' : ''}',
        ),
        const SizedBox(height: 14),
        ByteMeter(
          label: '서명 HTML 크기 (예산 4,500바이트)',
          used: bytes,
          budget: signatureBudgetBytes,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (profile.logoImage.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: LogoView(
                      dataUrl: profile.logoImage,
                      height: 56,
                      maxWidth: 168,
                    ),
                  ),
                Text(profile.displayName, style: theme.textTheme.titleMedium),
                if (profile.roleLine.isNotEmpty) Text(profile.roleLine),
                if (profile.intro.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      profile.intro,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  children: <Widget>[
                    if (profile.email.isNotEmpty)
                      Text(profile.email, style: theme.textTheme.bodySmall),
                    if (profile.phone.isNotEmpty)
                      Text(profile.phone, style: theme.textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 12),
                // 서명에 실제로 들어가는 QR 미리보기. 「QR 링크」 탭과 같이 휴대폰에서
                // 직접 그린다(앱은 INTERNET 권한이 없어 네트워크 이미지를 불러올 수 없다).
                // 서명 메일에 들어가는 QR은 받는 사람의 메일 클라이언트가 공개 주소에서
                // 불러온다.
                if (tooLongForQr)
                  Text(
                    '링크가 너무 길어 QR을 만들 수 없습니다. 서명에는 링크만 들어갑니다.\n'
                    '「QR 링크」 탭에서 축약 프로필을 쓰거나 링크를 복사해 보내세요.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  )
                else
                  QrImageView(
                    data: cardLink,
                    size: signatureQrDisplayPx.toDouble(),
                    backgroundColor: Colors.white,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                    semanticsLabel: '웹 명함 QR 코드',
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            FilledButton.icon(
              onPressed: onCopySignature,
              icon: const Icon(Icons.mark_email_read_outlined),
              label: const Text('메일 서명 복사 (QR 포함)'),
            ),
            OutlinedButton.icon(
              onPressed: onCopyHtml,
              icon: const Icon(Icons.code),
              label: const Text('HTML 코드 복사'),
            ),
            OutlinedButton.icon(
              onPressed: onCopyPlain,
              icon: const Icon(Icons.text_fields),
              label: const Text('텍스트 서명 복사'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '「메일 서명 복사」는 서식(HTML+텍스트)을 클립보드에 넣습니다. 서식 복사가 막힌 기기에서는 '
          'HTML 코드로 대신 넣고 그 사실을 알려 줍니다.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('생성된 HTML 보기'),
          children: <Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: theme.colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                html,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
