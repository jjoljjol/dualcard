import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/design_preset.dart';
import 'package:dualcard/core/profile_codec.dart';
import 'package:dualcard/data/profile_store.dart';
import 'package:dualcard/main.dart';
import 'package:dualcard/ui/backup_page.dart';
import 'package:dualcard/ui/design_page.dart';
import 'package:dualcard/ui/edit_page.dart';
import 'package:dualcard/ui/share_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Android 15·16(API 35·36)은 targetSdk 35 이상 앱에 edge-to-edge 를 강제한다.
/// 화면이 시스템 내비게이션 바(제스처 24dp·3버튼 48dp 안팎) 뒤까지 그려지므로,
/// 스크롤 목록의 아래 끝이 내비게이션 바에 가리지 않도록 아래 인셋을 더해 줘야 한다.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await DesignPresets.load();
  });

  const double navBar = 48;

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

  /// 내비게이션 바가 있는 기기 화면(기본 48px)을 만든다.
  Future<void> pumpWithNavBar(
    WidgetTester tester,
    Widget home, {
    double inset = navBar,
  }) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding(bottom: inset);
    tester.view.viewPadding = FakeViewPadding(bottom: inset);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await tester.pumpWidget(MaterialApp(home: home));
    await tester.pumpAndSettle();
  }

  /// 목록(ListView)의 아래 여백에 내비게이션 바 인셋이 들어갔는지 본다.
  void expectAboveNavBar(WidgetTester tester, Finder listView) {
    final ListView list = tester.widget<ListView>(listView);
    final EdgeInsets padding = list.padding! as EdgeInsets;
    expect(
      padding.bottom,
      greaterThanOrEqualTo(navBar),
      reason: '스크롤 목록의 아래 여백에 시스템 내비게이션 바 인셋이 들어가야 한다',
    );
    expect(
      padding.bottom,
      lessThan(navBar + 200),
      reason: '인셋을 두 번 더하지 않는다',
    );
  }

  testWidgets('명함 목록: 내비게이션 바 인셋을 아래 여백에 더한다', (WidgetTester tester) async {
    await pumpWithNavBar(tester, DualCardApp(store: InMemoryProfileStore()));
    expectAboveNavBar(tester, find.byType(ListView).first);
  });

  testWidgets('공유 화면 두 탭: 내비게이션 바 인셋을 아래 여백에 더한다', (WidgetTester tester) async {
    await pumpWithNavBar(tester, SharePage(profile: sample));
    expectAboveNavBar(tester, find.byType(ListView).first);

    await tester.tap(find.text('이메일 서명'));
    await tester.pumpAndSettle();
    expectAboveNavBar(tester, find.byType(ListView).last);
  });

  testWidgets('편집 화면: 내비게이션 바 인셋을 아래 여백에 더한다', (WidgetTester tester) async {
    await pumpWithNavBar(tester, EditPage(profile: sample));
    expectAboveNavBar(tester, find.byType(ListView).first);
  });

  testWidgets('디자인 화면: 내비게이션 바 인셋을 아래 여백에 더한다', (WidgetTester tester) async {
    await pumpWithNavBar(tester, DesignPage(profile: sample));
    expectAboveNavBar(tester, find.byType(ListView).first);
  });

  testWidgets('백업 화면: 내비게이션 바 인셋을 아래 여백에 더한다', (WidgetTester tester) async {
    final library = ProfileLibrary(
      profiles: <CardProfile>[sample],
      activeId: 'p1',
    );
    await pumpWithNavBar(tester, BackupPage(library: library));
    expectAboveNavBar(tester, find.byType(ListView).first);
  });

  testWidgets('내비게이션 바가 없으면 아래 여백은 원래 값(40) 그대로다', (WidgetTester tester) async {
    await pumpWithNavBar(tester, DesignPage(profile: sample), inset: 0);
    final ListView list = tester.widget<ListView>(find.byType(ListView).first);
    expect((list.padding! as EdgeInsets).bottom, 40);
  });

  testWidgets('공유 화면 서명 탭 안내가 실제 탭 이름(QR 링크)을 가리킨다', (WidgetTester tester) async {
    // 링크가 300바이트를 넘으면 서명 탭에 축약 링크 안내가 나온다.
    final CardProfile longProfile = CardProfile(
      id: 'long',
      fields: const <String, String>{
        'name': '홍길동',
        'englishName': 'Gildong Hong',
        'org': '(주)예시테크',
        'title': '제품팀 리더',
        'email': 'gildong@example.com',
        'phone': '010-0000-0000',
        'website': 'https://example.com/gildong',
        'sns': 'https://example.com/@gildong',
        'intro': '제품을 만듭니다. 여러 역할의 명함을 나눠 쓰고 메일 서명과 QR로 건넵니다.',
        'logoUrl': 'https://example.com/logo.png',
      },
    );
    expect(utf8Length(webcardUrlFor(longProfile)), greaterThan(qrBudgetBytes));

    await pumpWithNavBar(tester, SharePage(profile: longProfile));
    // 탭 이름은 「QR 링크」다. 안내도 같은 이름을 가리켜야 한다.
    expect(find.widgetWithText(Tab, 'QR 링크'), findsOneWidget);
    await tester.tap(find.text('이메일 서명'));
    await tester.pumpAndSettle();
    expect(find.textContaining('「QR 링크」 탭의 축약 링크'), findsOneWidget);
    expect(find.textContaining('「웹카드」 탭'), findsNothing);
  });
}
