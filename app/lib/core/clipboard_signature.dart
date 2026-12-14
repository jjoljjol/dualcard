import 'package:flutter/services.dart';

import 'card_profile.dart';
import 'signature_builder.dart';

/// 클립보드에 무엇을 넣었는지. 화면 안내 문구가 이 값으로 갈린다.
enum SignatureCopyResult {
  /// 서식(HTML+텍스트)이 함께 들어갔다. 메일 서명 칸에 그대로 붙여넣으면 된다.
  rich,

  /// 서식 복사가 막혀 HTML 코드를 넣었다. 메일의 HTML 편집 모드에 붙여넣어야 한다.
  htmlCode,

  /// 클립보드가 막혀 아무것도 넣지 못했다.
  failed,
}

/// Android 네이티브 클립보드(`ClipData.newHtmlText`)를 부르는 통로.
const MethodChannel clipboardHtmlChannel = MethodChannel('app.dualcard/clipboard');

/// 서식(HTML+텍스트)으로 클립보드에 넣는다. 안 되면 false.
Future<bool> copyRichSignature({
  required String html,
  required String text,
}) async {
  try {
    final String? result = await clipboardHtmlChannel.invokeMethod<String>(
      'copyHtml',
      <String, String>{'html': html, 'text': text},
    );
    return result == 'ok';
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

/// 명함 → 서명을 만들어 클립보드에 넣는다. QR은 공개 URL 이미지로 들어간다.
///
/// 1) 서식(HTML+텍스트) → 2) 안 되면 HTML 코드 → 3) 그것도 안 되면 실패.
/// 조용히 실패하지 않는다. [SignatureCopyResult]로 화면에 이유를 알린다.
Future<SignatureCopyResult> copySignatureWithFallback(CardProfile profile) async {
  final html = buildSignatureHtml(profile);
  if (await copyRichSignature(html: html, text: buildPlainSignature(profile))) {
    return SignatureCopyResult.rich;
  }
  try {
    await Clipboard.setData(ClipboardData(text: html));
    return SignatureCopyResult.htmlCode;
  } on Object {
    return SignatureCopyResult.failed;
  }
}

/// 결과별로 화면에 보여줄 한 줄 안내.
String signatureCopyMessage(SignatureCopyResult result, {bool overBudget = false}) {
  final String base = switch (result) {
    SignatureCopyResult.rich =>
      '서명(QR 포함)을 서식째 복사했습니다. 메일 서명 칸에 붙여넣으세요. '
          '메일이 이미지를 막으면 QR 대신 「명함 열기」 링크를 쓰세요.',
    SignatureCopyResult.htmlCode =>
      '서식 복사가 이 기기에서 막혀 서명 HTML 코드를 복사했습니다. '
          '메일의 HTML 편집 모드에 붙여넣으세요.',
    SignatureCopyResult.failed =>
      '클립보드에 넣지 못했습니다. 기기 설정에서 클립보드 권한을 확인하거나 '
          '공유 화면에서 HTML 코드를 직접 복사하세요.',
  };
  if (!overBudget) return base;
  return '$base (서명이 4,500바이트를 넘습니다. 소개·SNS를 줄여 주세요.)';
}
