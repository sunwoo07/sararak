import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/add_book_screen.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

const _hit = BookHit(
  isbn: '9791190090018',
  title: '어떤 만화',
  author: 'A',
  coverUrl: '',
);

Future<void> _pickFirstResult(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), '어떤');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
  await tester.tap(find.text('어떤 만화'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('장르를 모르는 책을 고르면 장르 선택을 먼저 묻는다', (tester) async {
    Genre? saved;
    var added = false;
    await tester.pumpWidget(
      MaterialApp(
        home: AddBookScreen(
          search: (_) async => [_hit],
          lookupGenre: (_) async => null,
          add: (isbn, {genre}) async {
            added = true;
            saved = genre;
          },
        ),
      ),
    );
    await _pickFirstResult(tester);
    expect(find.text('어떤 분위기의 책인가요?'), findsOneWidget);
    expect(added, isFalse);
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byIcon(Genre.mystery.icon),
      ),
    );
    await tester.pumpAndSettle();
    expect(saved, Genre.mystery);
  });

  testWidgets('장르를 알면 바로 등록한다', (tester) async {
    var added = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AddBookScreen(
          search: (_) async => [_hit],
          lookupGenre: (_) async => Genre.literature,
          add: (isbn, {genre}) async => added++,
        ),
      ),
    );
    await _pickFirstResult(tester);
    expect(find.text('어떤 분위기의 책인가요?'), findsNothing);
    expect(added, 1);
  });
}
