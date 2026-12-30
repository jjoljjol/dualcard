import 'package:dualcard/core/card_identity.dart' show signatureQrDisplayPx;
import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/design_preset.dart';
import 'package:dualcard/core/profile_codec.dart';
import 'package:dualcard/ui/share_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// 앱의 릴리스 빌드는 INTERNET 권한을 선언하지 않는다.
/// 그래서 「이메일 서명」 탭의 QR 미리보기는 네트워크 이미지(Image.network)가 아니라
/// 「QR 링크」 탭처럼 휴대폰에서 직접 그려야(qr_flutter QrImageView) 표시된다.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await DesignPresets.load();
  });

  final CardProfile sample = CardProfile(
    id: 'p1',
    fields: const <String, String>{
      'name': '홍길동',
      'org': '(주)예시테크',
      'title': '제품팀 리더',
      'email': 'gildong@example.com',
      'phone': '010-0000-0000',
    },
  );

  Future<void> pumpSignatureTab(
    WidgetTester tester,
    CardProfile profile,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: SharePage(profile: profile)));
    await tester.tap(find.text('이메일 서명'));
    await tester.pumpAndSettle();
  }

  testWidgets('이메일 서명 탭 QR 미리보기는 휴대폰에서 직접 그린다(네트워크 이미지 없음)', (
    WidgetTester tester,
  ) async {
    await pumpSignatureTab(tester, sample);

    // 서명 탭에는 네트워크 이미지를 불러오는 위젯이 없다.
    expect(find.byType(Image), findsNothing);

    final Finder preview = find.byWidgetPredicate(
      (Widget w) =>
          w is QrImageView && w.size == signatureQrDisplayPx.toDouble(),
    );
    expect(preview, findsOneWidget);

    final QrImageView qr = tester.widget<QrImageView>(preview);
    expect(qr.errorCorrectionLevel, QrErrorCorrectLevel.M);
    expect(qr.backgroundColor, Colors.white);
    expect(qr.semanticsLabel, '웹 명함 QR 코드');

    // 예전에 실패 문구가 서 있던 자리다. 이제는 뜨지 않는다.
    expect(find.textContaining('QR 이미지를 불러오지 못했습니다'), findsNothing);
  });

  testWidgets('링크가 QR 한도를 넘으면 미리보기 대신 안내 문구를 보여 준다', (WidgetTester tester) async {
    // 한글 한 줄 소개를 길게 넣어 웹카드 링크를 QR 최대 페이로드(2331바이트) 위로 올린다.
    final CardProfile huge = sample.withField('intro', '가' * 1500);
    expect(utf8Length(webcardUrlFor(huge)), greaterThan(2331));

    await pumpSignatureTab(tester, huge);

    expect(find.byType(Image), findsNothing);
    expect(find.byType(QrImageView), findsNothing);
    expect(find.textContaining('링크가 너무 길어 QR을 만들 수 없습니다'), findsOneWidget);
  });
}
