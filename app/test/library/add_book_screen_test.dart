import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/add_book_screen.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/library/manual_book_screen.dart';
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

  testWidgets('검색 전에는 직접 입력 버튼이 없다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: AddBookScreen(search: (_) async => [])),
    );
    expect(find.text('찾는 책이 없나요? 직접 입력'), findsNothing);
  });

  testWidgets('검색 결과가 0개면 직접 입력 버튼만, 누르면 검색어가 채워지고 등록 후 닫힌다', (tester) async {
    Object? args;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AddBookScreen(
                  search: (_) async => [],
                  addManual: ({
                    required title,
                    author,
                    pages,
                    required genre,
                  }) async => args = (title, genre),
                ),
              ),
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' 없는책 ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
    await tester.tap(find.text('찾는 책이 없나요? 직접 입력'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '없는책'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Genre.mystery.icon));
    await tester.pumpAndSettle();
    expect(args, ('없는책', Genre.mystery));
    expect(find.byType(AddBookScreen), findsNothing);
    expect(find.text('열기'), findsOneWidget);
  });

  testWidgets('스캔한 책이 YES24에 없으면 안내와 직접 입력', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AddBookScreen(
          scan: (_) async => '9788936434120',
          lookup: (_) async => null,
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.qr_code_scanner));
    await tester.pumpAndSettle();
    expect(find.text('YES24에 없는 책이에요'), findsOneWidget);
    await tester.tap(find.text('직접 입력'));
    await tester.pumpAndSettle();
    expect(find.byType(ManualBookScreen), findsOneWidget);
  });

  testWidgets('스캔한 책을 찾으면 장르를 묻는다', (tester) async {
    final added = <(String, Genre)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: AddBookScreen(
          add: (isbn, {required genre}) async => added.add((isbn, genre)),
          scan: (_) async => _hit.isbn,
          lookup: (_) async => _hit,
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.qr_code_scanner));
    await tester.pumpAndSettle();
    expect(find.text('어떤 분위기의 책인가요?'), findsOneWidget);
    await tester.tap(find.byIcon(Genre.mystery.icon).last);
    await tester.pumpAndSettle();
    expect(added, [(_hit.isbn, Genre.mystery)]);
  });
}
