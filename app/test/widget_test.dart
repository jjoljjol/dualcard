import 'package:dualcard/data/profile_store.dart';
import 'package:dualcard/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('명함 목록을 보여주고 새 명함을 만들 수 있다', (WidgetTester tester) async {
    await tester.pumpWidget(DualCardApp(store: InMemoryProfileStore()));
    await tester.pumpAndSettle();

    expect(find.text('내명함만들기'), findsOneWidget);
    // 카드 미리보기와 카드 아래 이름이 같이 보인다.
    expect(find.text('홍길동'), findsWidgets);

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('이샘플'), findsWidgets);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(find.text('명함 만들기'), findsOneWidget);
    expect(find.text('이름 *'), findsOneWidget);
  });

  testWidgets('이름이 없으면 저장하지 않는다', (WidgetTester tester) async {
    await tester.pumpWidget(DualCardApp(store: InMemoryProfileStore()));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pump();

    expect(find.text('이름을 넣어주세요. 이름은 명함의 필수 항목입니다.'), findsOneWidget);
    expect(find.text('명함 만들기'), findsOneWidget);
  });
}
