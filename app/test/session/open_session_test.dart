import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/session/end_input.dart';
import 'package:sararak/features/session/open_session.dart';
import 'package:sararak/features/session/session_controller.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

class FakeSession extends SessionController {
  FakeSession(this.s);
  final SessionState? s;
  var stopped = false;
  @override
  SessionState? build() => s;
  @override
  EndArgs? endArgs() =>
      EndArgs(row: s!.row, book: s!.book, endedAt: DateTime(2026, 11, 17, 21));
  @override
  Future<void> stop() async {
    stopped = true;
    state = null;
  }
}

SessionState open(String isbn, String title) => SessionState(
  row: SessionRow(
    id: 's',
    isbn: isbn,
    startedAt: DateTime(2026, 11, 17, 20),
    mood: Mood.calm,
    dayPart: DayPart.evening,
    ambientKey: 'rain',
  ),
  book: MyBook(isbn: isbn, title: title, addedAt: DateTime(2026)),
);

late FakeSession fake;
EndArgs? endExtra;

Future<void> pump(WidgetTester t, SessionState? s) async {
  fake = FakeSession(s);
  endExtra = null;
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => TextButton(
          onPressed: () => openSession(context, 'B'),
          onLongPress: () {
            for (var i = 0; i < 4; i++) {
              openSession(context, 'B');
            }
          },
          child: const Text('B 읽기'),
        ),
      ),
      GoRoute(
        path: '/session/end',
        builder: (_, st) {
          endExtra = st.extra as EndArgs?;
          return const Text('끝내기 화면');
        },
      ),
      GoRoute(
        path: '/session/:isbn',
        builder: (_, st) => Text('세션 ${st.pathParameters['isbn']}'),
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: [sessionControllerProvider.overrideWith(() => fake)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await t.pump();
  await t.tap(find.text('B 읽기'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('열린 세션이 없으면 바로 그 책 세션', (t) async {
    await pump(t, null);
    expect(find.text('세션 B'), findsOneWidget);
  });

  testWidgets('같은 책이 열려 있으면 묻지 않는다', (t) async {
    await pump(t, open('B', '이기적 유전자'));
    expect(find.text('세션 B'), findsOneWidget);
  });

  testWidgets('다른 책이 열려 있으면 묻고, 읽던 책으로 가면 그 세션', (t) async {
    await pump(t, open('A', '군주론'));
    expect(find.text('『군주론』 세션을 끝내고 이 책을 시작할까요?'), findsOneWidget);
    await t.tap(find.text('읽던 책으로'));
    await t.pumpAndSettle();
    expect(find.text('세션 A'), findsOneWidget);
    expect(fake.stopped, isFalse);
  });

  testWidgets('끝내고 시작은 세션을 멈추고 다음 책을 들고 끝내기로', (t) async {
    await pump(t, open('A', '군주론'));
    await t.tap(find.text('끝내고 시작'));
    await t.pumpAndSettle();
    expect(find.text('끝내기 화면'), findsOneWidget);
    expect(fake.stopped, isTrue);
    expect(endExtra?.next, 'B');
    expect(endExtra?.book.isbn, 'A');
  });

  testWidgets('취소하면 아무것도 하지 않는다', (t) async {
    await pump(t, open('A', '군주론'));
    await t.tap(find.text('취소'));
    await t.pumpAndSettle();
    expect(find.text('B 읽기'), findsOneWidget);
    expect(fake.stopped, isFalse);
  });

  testWidgets('연달아 불러도 세션 화면은 하나', (t) async {
    await pump(t, null);
    GoRouter.of(t.element(find.text('세션 B'))).pop();
    await t.pumpAndSettle();
    await t.longPress(find.text('B 읽기'));
    await t.pumpAndSettle();
    GoRouter.of(t.element(find.text('세션 B'))).pop();
    await t.pumpAndSettle();
    expect(find.text('B 읽기'), findsOneWidget);
    expect(find.text('세션 B'), findsNothing);
  });
}
