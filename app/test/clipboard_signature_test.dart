import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/clipboard_signature.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sample = CardProfile(
    id: 'p1',
    fields: const <String, String>{
      'name': '홍길동',
      'org': '(주)예시테크',
      'email': 'gildong@example.com',
    },
  );

  final List<MethodChannel> mocked = <MethodChannel>[];

  setUp(() {
    mocked.clear();
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in mocked) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  void mockChannel(
    MethodChannel channel,
    Future<Object?> Function(MethodCall call) handler,
  ) {
    mocked.add(channel);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, handler);
  }

  test('서식 복사가 되면 rich — QR이 든 HTML과 텍스트를 함께 넣는다', () async {
    MethodCall? captured;
    mockChannel(clipboardHtmlChannel, (MethodCall call) async {
      captured = call;
      return 'ok';
    });

    final result = await copySignatureWithFallback(sample);

    expect(result, SignatureCopyResult.rich);
    expect(captured!.method, 'copyHtml');
    final args = captured!.arguments as Map<Object?, Object?>;
    expect(args['html'], contains('api.qrserver.com/v1/create-qr-code/'));
    expect(args['html'], contains('웹 명함 QR'));
    expect(args['text'], contains('gildong@example.com'));
  });

  test('기기에 네이티브 채널이 없으면 HTML 코드로 대신 넣는다', () async {
    String? clipboardText;
    mockChannel(clipboardHtmlChannel, (MethodCall call) async {
      throw MissingPluginException('no native handler');
    });
    mockChannel(SystemChannels.platform, (MethodCall call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardText = (call.arguments as Map<Object?, Object?>)['text']
            as String?;
      }
      return null;
    });

    final result = await copySignatureWithFallback(sample);

    expect(result, SignatureCopyResult.htmlCode);
    expect(clipboardText, contains('<table role="presentation"'));
    expect(signatureCopyMessage(result), contains('HTML 편집 모드'));
  });

  test('클립보드가 모두 막히면 failed로 알린다', () async {
    mockChannel(clipboardHtmlChannel, (MethodCall call) async {
      throw PlatformException(code: 'clipboard_failed');
    });
    mockChannel(SystemChannels.platform, (MethodCall call) async {
      throw PlatformException(code: 'clipboard_failed');
    });

    final result = await copySignatureWithFallback(sample);

    expect(result, SignatureCopyResult.failed);
    expect(signatureCopyMessage(result), contains('넣지 못했습니다'));
  });

  test('바이트 초과 경고를 안내 문구에 붙인다', () {
    final message = signatureCopyMessage(
      SignatureCopyResult.rich,
      overBudget: true,
    );
    expect(message, contains('4,500'));
  });
}
