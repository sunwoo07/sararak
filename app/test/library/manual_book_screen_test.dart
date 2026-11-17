import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/manual_book_screen.dart';
import 'package:sararak/features/sound/sound_types.dart';

Finder get _next => find.widgetWithText(FilledButton, '다음');

void main() {
  testWidgets('제목이 비면 다음 비활성, 페이지 0이면 안내', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ManualBookScreen(
          add: ({required title, author, pages, required genre}) async {},
        ),
      ),
    );
    expect(tester.widget<FilledButton>(_next).onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, '제목'), '책');
    await tester.pump();
    expect(tester.widget<FilledButton>(_next).onPressed, isNotNull);
    await tester.enterText(find.widgetWithText(TextField, '전체 페이지 (선택)'), '0');
    await tester.pump();
    expect(find.text('1 이상으로 적어 주세요'), findsOneWidget);
    expect(tester.widget<FilledButton>(_next).onPressed, isNull);
  });

  testWidgets('입력 후 장르를 고르면 add가 trim된 값으로 불린다', (tester) async {
    Object? args;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            // 실제처럼 책 추가 화면 위에 올려 두 화면이 닫히는지 본다
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ManualBookScreen(
                        initialTitle: ' 책 ',
                        add:
                            ({
                              required title,
                              author,
                              pages,
                              required genre,
                            }) async => args = (
                              title: title,
                              author: author,
                              pages: pages,
                              genre: genre,
                            ),
                      ),
                    ),
                  ),
                  child: const Text('중간'),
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
    await tester.tap(find.text('중간'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '전체 페이지 (선택)'),
      '320',
    );
    await tester.tap(_next);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Genre.poetry.icon));
    await tester.pumpAndSettle();
    expect(args, (title: '책', author: null, pages: 320, genre: Genre.poetry));
    expect(find.text('열기'), findsOneWidget);
  });
}
