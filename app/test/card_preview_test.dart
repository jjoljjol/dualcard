import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/main.dart';
import 'package:dualcard/data/profile_store.dart';
import 'package:dualcard/ui/card_preview.dart';
import 'package:dualcard/ui/card_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 1×1 투명 PNG. 로고 캐시 시험용 가상 값이다.
const String tinyPng =
    'data:image/png;base64,'
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8AARAA'
    'B/gG7n9W9AAAAAElFTkSuQmCC';

void main() {
  final sample = CardProfile(
    id: 'p1',
    fields: const <String, String>{
      'label': '본캐 (회사)',
      'name': '홍길동',
      'englishName': 'Gildong Hong',
      'org': '(주)예시테크',
      'title': '제품팀 리더',
      'email': 'gildong@example.com',
      'phone': '010-0000-0000',
      'intro': '제품을 만듭니다.',
    },
  );

  Widget wrap(Widget child) =>
      MaterialApp(home: Scaffold(body: Center(child: child)));

  testWidgets('카드는 실제 명함 비율(91:55)이고 이름·역할·연락처가 보인다', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(CardPreview(profile: sample, width: 320)));

    final ratio = tester.widget<AspectRatio>(find.byType(AspectRatio));
    expect(ratio.aspectRatio, closeTo(91 / 55, 1e-9));
    expect(CardStyle.aspectRatio, closeTo(91 / 55, 1e-9));

    expect(find.text('홍길동'), findsOneWidget);
    expect(find.text('Gildong Hong'), findsOneWidget);
    expect(find.text('제품팀 리더 · (주)예시테크'), findsOneWidget);
    expect(find.textContaining('gildong@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('좁은 폭에서 긴 글자는 잘리지만 이름은 남는다', (WidgetTester tester) async {
    final longText = CardProfile(
      id: 'long',
      fields: <String, String>{
        'name': '홍길동',
        'org': '(주)아주아주긴이름의예시테크주식회사',
        'title': '아주 긴 직함 이름을 가진 제품팀 리더 겸 디자이너',
        'intro': '가' * 200,
        'email': 'gildong@example.com',
        'phone': '010-0000-0000',
        'englishName': 'Gildong Hong With A Very Long English Name',
      },
    );

    await tester.pumpWidget(wrap(CardPreview(profile: longText, width: 160)));

    expect(tester.takeException(), isNull);
    expect(find.text('홍길동'), findsOneWidget);

    final intro = tester.widget<Text>(find.text('가' * 200));
    expect(intro.maxLines, 1);
    expect(intro.overflow, TextOverflow.ellipsis);

    final name = tester.widget<Text>(find.text('홍길동'));
    expect(name.maxLines, 1);
  });

  test('로고 바이트는 한 번만 풀고 캐시에서 다시 쓴다', () {
    LogoBytesCache.clear();
    final withLogo = CardProfile(
      id: 'logo',
      fields: const <String, String>{'name': '홍길동', 'logoImage': tinyPng},
    );

    final first = LogoBytesCache.bytesFor(withLogo);
    final second = LogoBytesCache.bytesFor(withLogo);

    expect(first, isNotNull);
    expect(identical(first, second), isTrue);
    expect(LogoBytesCache.length, 1);

    LogoBytesCache.clear();
    expect(
      LogoBytesCache.bytesFor(
        CardProfile(id: 'l2', fields: const <String, String>{'name': '홍길동'}),
      ),
      isNull,
    );
  });

  testWidgets('명함이 없으면 빈 상태 안내를 보여준다', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const EmptyCardsNotice()));

    expect(find.text('아직 명함이 없습니다.'), findsOneWidget);
    expect(find.textContaining('명함 추가'), findsOneWidget);
  });

  testWidgets('목록은 명함 수만큼 카드를 그린다', (WidgetTester tester) async {
    await tester.pumpWidget(DualCardApp(store: InMemoryProfileStore()));
    await tester.pumpAndSettle();

    expect(find.byType(CardPreview), findsWidgets);
    expect(find.text('홍길동'), findsWidgets);

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('이샘플'), findsWidgets);
    // 상세 정보(이메일)는 카드에 한 줄로만 들어가고, 목록 캡션에는 반복되지 않는다.
    expect(find.text('gildong@example.com'), findsNothing);
  });

  testWidgets('명함 20장도 스크롤할 수 있다', (WidgetTester tester) async {
    // 휴대폭 화면에서 20장을 끝까지 내려 본다.
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final many = <CardProfile>[
      for (int i = 0; i < 20; i++)
        CardProfile(
          id: 'p$i',
          fields: <String, String>{
            'name': '사용자$i',
            'org': '(주)예시테크',
            'title': '팀원',
            'email': 'user$i@example.com',
            'logoImage': i.isEven ? tinyPng : '',
          },
        ),
    ];
    final store = InMemoryProfileStore(
      ProfileLibrary(profiles: many, activeId: 'p0'),
    );

    await tester.pumpWidget(DualCardApp(store: store));
    await tester.pumpAndSettle();

    // 카드 안과 카드 아래에 이름이 함께 보인다.
    expect(find.text('사용자0'), findsWidgets);
    // 20장을 끝까지 스크롤해도 문제없이 그려진다.
    for (int i = 0; i < 12; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
    }
    expect(find.text('사용자19'), findsWidgets);
    expect(tester.takeException(), isNull);
    // 로고가 있는 명함이 여러 장이어도 캐시 항목은 늘지 않는다(같은 이미지).
    expect(LogoBytesCache.length, 1);
  });
}
