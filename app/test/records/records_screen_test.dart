import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/records/records_screen.dart';
import 'package:sararak/features/session/session_controller.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/replay.dart';
import 'package:sararak/features/sound/sound_types.dart';

import '../fakes.dart';

final today = DateTime(2026, 11, 17, 12);

PastSession sess(String id, DateTime start, {int min = 72}) => PastSession(
  id: id,
  isbn: 'A',
  startedAt: start,
  endedAt: start.add(Duration(minutes: min)),
  pausedMs: 0,
  mood: Mood.calm,
  dayPart: DayPart.night,
  ambientKey: 'rain',
  trackCount: 1,
  startPage: 120,
  endPage: 158,
  weather: Weather.rain,
);

class NoSession extends SessionController {
  @override
  SessionState? build() => null;
}

void main() {
  DateTime? lastFrom, lastTo;
  var clock = today;

  Future<void> pump(WidgetTester t, List<PastSession> all) async {
    lastFrom = lastTo = null;
    clock = today;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          replayPlayersProvider.overrideWithValue((
            music: FakePlayer(),
            ambient: FakePlayer(),
          )),
          sessionControllerProvider.overrideWith(NoSession.new),
        ],
        child: MaterialApp(
          home: RecordsScreen(
            now: () => clock,
            loadBooks: () async => [
              MyBook(isbn: 'A', title: '나의 책', addedAt: DateTime(2026)),
            ],
            loadSessions: (from, to) async {
              lastFrom = from;
              lastTo = to;
              return all
                  .where(
                    (s) =>
                        !s.startedAt.isBefore(from) && s.startedAt.isBefore(to),
                  )
                  .toList();
            },
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump();
  }

  testWidgets('처음엔 오늘이 선택되고 오늘 세션 카드가 보인다', (t) async {
    await pump(t, [sess('s1', DateTime(2026, 11, 17, 9))]);
    expect(find.text('2026년 11월'), findsOneWidget);
    expect(find.text('나의 책'), findsOneWidget);
    expect(find.textContaining('p.120→158'), findsOneWidget);
    expect(find.byIcon(Weather.rain.icon), findsWidgets);
    expect(find.text('도서 정보 제공: 예스24'), findsOneWidget);
  });

  testWidgets('이번 달에서는 다음 달 화살표가 비활성', (t) async {
    await pump(t, []);
    final next = find.widgetWithIcon(IconButton, Icons.chevron_right);
    expect(t.widget<IconButton>(next).onPressed, isNull);
    await t.fling(find.text('일'), const Offset(-300, 0), 1000); // 다음 달 쪽
    await t.pump();
    expect(find.text('2026년 11월'), findsOneWidget);
    await t.fling(find.text('일'), const Offset(300, 0), 1000); // 이전 달 쪽
    await t.pump();
    await t.pump();
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(t.widget<IconButton>(next).onPressed, isNotNull);
    await t.fling(find.text('일'), const Offset(-300, 0), 1000);
    await t.pump();
    await t.pump();
    expect(find.text('2026년 11월'), findsOneWidget);
  });

  testWidgets('이전 달로 가면 선택이 지워지고 그 달 범위로 다시 조회', (t) async {
    await pump(t, [sess('s1', DateTime(2026, 11, 17, 9))]);
    await t.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
    await t.pump();
    await t.pump();
    expect(lastFrom, DateTime(2026, 10, 1));
    expect(lastTo, DateTime(2026, 11, 1));
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(find.text('나의 책'), findsNothing);
    expect(find.text('이날은 읽은 기록이 없어요'), findsNothing);
  });

  testWidgets('읽지 않은 날을 누르면 안내 문구', (t) async {
    await pump(t, [sess('s1', DateTime(2026, 11, 17, 9))]);
    await t.tap(find.text('10'));
    await t.pump();
    expect(find.text('이날은 읽은 기록이 없어요'), findsOneWidget);
    expect(find.text('나의 책'), findsNothing);
  });

  testWidgets('지난 달에서 날짜를 골랐다가 이번 달로 오면 오늘이 선택된다', (t) async {
    await pump(t, [sess('s1', DateTime(2026, 11, 17, 9))]);
    await t.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
    await t.pump();
    await t.pump();
    expect(find.text('날짜를 눌러 그날의 기록을 보세요'), findsOneWidget);
    await t.tap(find.text('3'));
    await t.pump();
    await t.tap(find.widgetWithIcon(IconButton, Icons.chevron_right));
    await t.pump();
    await t.pump();
    expect(find.text('나의 책'), findsOneWidget);
  });

  testWidgets('미래 날짜는 고를 수 없다', (t) async {
    await pump(t, [sess('s1', DateTime(2026, 11, 17, 9))]);
    await t.tap(find.text('20'));
    await t.pump();
    expect(find.text('나의 책'), findsOneWidget);
    expect(find.text('이날은 읽은 기록이 없어요'), findsNothing);
  });

  testWidgets('달을 옮기는 동안은 이전 달 데이터 대신 로딩을 보인다', (t) async {
    final gate = Completer<List<PastSession>>();
    var calls = 0;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          replayPlayersProvider.overrideWithValue((
            music: FakePlayer(),
            ambient: FakePlayer(),
          )),
          sessionControllerProvider.overrideWith(NoSession.new),
        ],
        child: MaterialApp(
          home: RecordsScreen(
            now: () => today,
            loadBooks: () async => [
              MyBook(isbn: 'A', title: '나의 책', addedAt: DateTime(2026)),
            ],
            loadSessions: (from, to) async => ++calls == 1
                ? [sess('s1', DateTime(2026, 11, 17, 9))]
                : gate.future,
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('나의 책'), findsOneWidget);
    await t.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('나의 책'), findsNothing);
    gate.complete([]);
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('처음 책 목록에 없는 isbn의 세션이 오면 책을 다시 조회해 제목이 보인다', (t) async {
    var bookCalls = 0;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          replayPlayersProvider.overrideWithValue((
            music: FakePlayer(),
            ambient: FakePlayer(),
          )),
          sessionControllerProvider.overrideWith(NoSession.new),
        ],
        child: MaterialApp(
          home: RecordsScreen(
            now: () => today,
            loadBooks: () async => [
              if (++bookCalls > 1)
                MyBook(isbn: 'A', title: '새 책', addedAt: DateTime(2026)),
            ],
            loadSessions: (from, to) async => [
              if (from == DateTime(2026, 11))
                sess('s1', DateTime(2026, 11, 17, 9)),
            ],
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('새 책'), findsNothing);
    // 다른 달에 다녀오면 세션을 다시 읽고, 맵에 없는 isbn이라 책도 다시 읽는다
    await t.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
    await t.pump();
    await t.pump();
    await t.tap(find.widgetWithIcon(IconButton, Icons.chevron_right));
    await t.pump();
    await t.pump();
    await t.tap(find.text('17'));
    await t.pump();
    expect(bookCalls, 2);
    expect(find.text('새 책'), findsOneWidget);
  });

  testWidgets('앱으로 돌아오면 바뀐 책 정보도 다시 읽는다', (t) async {
    var title = '옛 제목';
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          replayPlayersProvider.overrideWithValue((
            music: FakePlayer(),
            ambient: FakePlayer(),
          )),
          sessionControllerProvider.overrideWith(NoSession.new),
        ],
        child: MaterialApp(
          home: RecordsScreen(
            now: () => today,
            loadBooks: () async => [
              MyBook(isbn: 'A', title: title, addedAt: DateTime(2026)),
            ],
            loadSessions: (from, to) async => [
              sess('s1', DateTime(2026, 11, 17, 9)),
            ],
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('옛 제목'), findsOneWidget);
    // 다른 탭에서 책을 고친 것처럼(장르도 같은 경로로 반영된다)
    title = '새 제목';
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await t.pump();
    expect(find.text('새 제목'), findsOneWidget);
  });

  testWidgets('앱으로 돌아왔을 때 날짜가 바뀌었으면 새 달 오늘로 옮긴다', (t) async {
    await pump(t, const []);
    clock = DateTime(2026, 12, 1, 9);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump();
    await t.pump();
    expect(lastFrom, DateTime(2026, 12, 1));
    expect(find.text('2026년 12월'), findsOneWidget);
  });

  testWidgets('같은 날 앱으로 돌아오면 예외 없이 세션을 다시 읽는다', (t) async {
    await pump(t, const []);
    lastFrom = null;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(t.takeException(), isNull);
    expect(lastFrom, DateTime(2026, 11, 1));
  });
}
