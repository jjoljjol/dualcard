import 'package:flutter/material.dart';

import '../core/logo_image.dart';

/// 명함 로고 표시. `data:image/jpeg;base64,...` 값을 메모리에서 그린다.
///
/// 값이 없거나 형식이 다르면 아무것도 그리지 않는다. 로고가 없어도 명함은 그대로 동작한다.
class LogoView extends StatelessWidget {
  const LogoView({
    super.key,
    required this.dataUrl,
    this.height = 40,
    this.maxWidth = 120,
  });

  final String dataUrl;
  final double height;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final bytes = decodeDataUrl(dataUrl);
    if (bytes == null) return const SizedBox.shrink();
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: height),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Image.memory(
        bytes,
        height: height,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
  }
}
