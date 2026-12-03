import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/session/now_playing_bar.dart';
import 'package:sararak/features/session/session_controller.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

class _Fake extends SessionController {
  _Fake(this.s);
  final SessionState? s;
  @override
  SessionState? build() => s;
}

SessionState state({Track? track, bool hasMusic = true}) => SessionState(
  row: SessionRow(
    id: 's',
    isbn: 'A',
    startedAt: DateTime(2026, 11, 17, 20),
    mood: Mood.calm,
    dayPart: DayPart.evening,
    ambientKey: 'rain',
  ),
  book: MyBook(isbn: 'A', title: '책 제목', addedAt: DateTime(2026)),
  track: track,
  hasMusic: hasMusic,
);

Future<void> pump(WidgetTester t, SessionState? s) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(bottomNavigationBar: NowPlayingBar()),
      ),
      GoRoute(
        path: '/session/:isbn',
        builder: (_, st) => Text('세션 ${st.pathParameters['isbn']}'),
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: [sessionControllerProvider.overrideWith(() => _Fake(s))],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await t.pump();
}

void main() {
  testWidgets('세션이 없으면 보이지 않는다', (t) async {
    await pump(t, null);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('곡 이름과 책 제목, 누르면 세션 화면', (t) async {
    await pump(
      t,
      state(
        track: const Track(
          id: 't',
          kind: 'music',
          title: '고요한 피아노',
          url: 'u',
          moods: [],
        ),
      ),
    );
    expect(find.text('고요한 피아노'), findsOneWidget);
    expect(find.text('책 제목'), findsOneWidget);
    // 화면 아래쪽에 낮게 붙는다
    expect(t.getSize(find.byType(NowPlayingBar)).height, lessThan(80));
    expect(t.getTopLeft(find.text('고요한 피아노')).dy, greaterThan(500));
    await t.tap(find.text('책 제목'));
    await t.pumpAndSettle();
    expect(find.text('세션 A'), findsOneWidget);
  });

  testWidgets('음악이 없는 세션', (t) async {
    await pump(t, state(hasMusic: false));
    expect(find.text('음악 없이 읽는 중'), findsOneWidget);
  });

  testWidgets('빠르게 두 번 눌러도 세션 화면은 한 겹', (t) async {
    await pump(t, state());
    // 첫 탭의 화면 전환이 그려지기 전에 다시 누른다
    await t.tap(find.text('책 제목'));
    await t.tap(find.text('책 제목'));
    await t.pumpAndSettle();
    expect(find.text('세션 A', skipOffstage: false), findsOneWidget);
  });
}
