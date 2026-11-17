import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/add_book_screen.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

const _hit = BookHit(
  isbn: '9788954651135',
  title: '살인자의 기억법',
  author: '김영하',
  coverUrl: '',
);

Future<List<(String, Genre)>> _pump(WidgetTester tester) async {
  final added = <(String, Genre)>[];
  await tester.pumpWidget(
    MaterialApp(
      home: AddBookScreen(
        search: (_) async => [_hit],
        add: (isbn, {required genre}) async => added.add((isbn, genre)),
      ),
    ),
  );
  await tester.enterText(find.byType(TextField), '살인자');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
  return added;
}

void main() {
  testWidgets('책을 고르면 항상 장르를 묻고, 고른 장르로 등록한다', (tester) async {
    final added = await _pump(tester);
    await tester.tap(find.text('살인자의 기억법'));
    await tester.pumpAndSettle();
    expect(find.text('어떤 분위기의 책인가요?'), findsOneWidget);
    expect(added, isEmpty);
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byIcon(Genre.mystery.icon),
      ),
    );
    await tester.pumpAndSettle();
    expect(added, [('9788954651135', Genre.mystery)]);
  });

  testWidgets('장르 시트를 닫으면 등록하지 않는다', (tester) async {
    final added = await _pump(tester);
    await tester.tap(find.text('살인자의 기억법'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10)); // 시트 바깥
    await tester.pumpAndSettle();
    expect(added, isEmpty);
  });

  testWidgets('예스24 출처를 표기한다', (tester) async {
    await _pump(tester);
    expect(find.textContaining('예스24'), findsOneWidget);
  });
}
