import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/core/widgets/lp_disc.dart';
import 'package:sararak/features/session/session_controller.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/session/session_screen.dart';
import 'package:sararak/features/sound/sound_types.dart';

class FakeController extends SessionController {
  FakeController(this.initial);
  final SessionState initial;
  final calls = <String>[];

  @override
  SessionState? build() => initial;
  @override
  Future<void> togglePause() async => calls.add('togglePause');
  @override
  Future<void> toggleMusic() async => calls.add('toggleMusic');
  @override
  Future<void> toggleAmbient() async => calls.add('toggleAmbient');
}

const _track = Track(
  id: 't',
  kind: 'music',
  title: 'Low Cello No.3',
  url: 'u',
  moods: ['tense'],
);

Future<FakeController> pumpSession(
  WidgetTester tester, {
  Weather? weather = Weather.rain,
  DayPart part = DayPart.night,
  Genre genre = Genre.mystery,
  Track? track = _track,
  bool noMusic = false,
}) async {
  final c = FakeController(
    SessionState(
      row: SessionRow(
        id: 's',
        isbn: '9788954651135',
        startedAt: DateTime.now().subtract(const Duration(minutes: 42)),
        mood: Mood.tense,
        weather: weather,
        dayPart: part,
        ambientKey: 'rain',
      ),
      book: MyBook(
        isbn: '9788954651135',
        title: '살인자의 기억법',
        author: '김영하',
        genre: genre,
        addedAt: DateTime(2026),
      ),
      track: track,
      ambientTitle: '빗소리',
      hasMusic: !noMusic,
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionControllerProvider.overrideWith(() => c)],
      child: const MaterialApp(home: SessionScreen(isbn: '9788954651135')),
    ),
  );
  await tester.pump();
  return c;
}

void main() {
  testWidgets('선곡 이유는 아이콘만, 날씨가 없으면 두 개', (tester) async {
    await pumpSession(tester, weather: null);
    expect(find.byIcon(Genre.mystery.icon), findsOneWidget);
    expect(find.byIcon(DayPart.night.icon), findsOneWidget);
    expect(find.byIcon(Weather.rain.icon), findsNothing);
  });

  testWidgets('날씨가 있으면 아이콘 세 개', (tester) async {
    await pumpSession(tester);
    expect(find.byIcon(Weather.rain.icon), findsOneWidget);
    expect(find.text('Low Cello No.3'), findsOneWidget);
    expect(find.text('빗소리'), findsOneWidget);
  });

  testWidgets('홈으로 내리기 버튼이 있다', (tester) async {
    await pumpSession(tester);
    expect(find.byTooltip('홈으로'), findsOneWidget);
  });

  testWidgets('곡이 없으면 LP와 음악 버튼이 없고 환경음 버튼은 있다', (tester) async {
    await pumpSession(tester, track: null, noMusic: true);
    expect(find.byType(LpDisc), findsNothing);
    expect(find.byKey(const Key('toggle-music')), findsNothing);
    expect(find.byKey(const Key('toggle-ambient')), findsOneWidget);
  });

  testWidgets('세션 일시정지와 음악 끄기는 각자 컨트롤러를 부른다', (tester) async {
    final c = await pumpSession(tester);
    await tester.tap(find.byKey(const Key('pause-session')));
    await tester.tap(find.byKey(const Key('toggle-music')));
    await tester.tap(find.byKey(const Key('toggle-ambient')));
    expect(c.calls, ['togglePause', 'toggleMusic', 'toggleAmbient']);
  });

  testWidgets('읽은 시간을 보여준다', (tester) async {
    await pumpSession(tester);
    expect(find.textContaining('00:42:'), findsOneWidget);
  });

  testWidgets('책 정보 출처로 예스24를 표기한다', (tester) async {
    await pumpSession(tester);
    expect(find.textContaining('예스24'), findsOneWidget);
  });
}
