import 'package:flutter/material.dart';

/// 안내 문구 상자. 모든 화면이 같은 모양으로 경고를 보여주게 한 곳에 둔다.
enum NoticeTone { info, warn, danger }

class NoticeBox extends StatelessWidget {
  const NoticeBox({super.key, required this.text, this.tone = NoticeTone.info});

  final String text;
  final NoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (
      Color background,
      Color border,
      Color icon,
      IconData iconData,
    ) = switch (tone) {
      NoticeTone.info => (
        scheme.primaryContainer.withValues(alpha: 0.35),
        scheme.primary.withValues(alpha: 0.35),
        scheme.primary,
        Icons.info_outline,
      ),
      NoticeTone.warn => (
        const Color(0xFFFFFBEB),
        const Color(0xFFFDE68A),
        const Color(0xFFB45309),
        Icons.warning_amber_rounded,
      ),
      NoticeTone.danger => (
        const Color(0xFFFEF2F2),
        const Color(0xFFFECACA),
        const Color(0xFFB91C1C),
        Icons.report_gmailerrorred_outlined,
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(iconData, size: 18, color: icon),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(height: 1.55),
            ),
          ),
        ],
      ),
    );
  }
}

/// 바이트 예산 표시. 지금 값 / 상한과 진행 막대를 함께 보여준다.
class ByteMeter extends StatelessWidget {
  const ByteMeter({
    super.key,
    required this.label,
    required this.used,
    required this.budget,
  });

  final String label;
  final int used;
  final int budget;

  @override
  Widget build(BuildContext context) {
    final over = used > budget;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
            Text(
              '$used / $budget bytes',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: over ? theme.colorScheme.error : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: (used / budget).clamp(0, 1),
            minHeight: 8,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            color: over ? theme.colorScheme.error : const Color(0xFF15803D),
          ),
        ),
      ],
    );
  }
}
