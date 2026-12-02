import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:sararak/core/widgets/replay_button.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/session/session_controller.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/replay.dart';
import 'package:sararak/features/sound/sound_types.dart';

import '../fakes.dart';

PastSession session(String id, {int trackCount = 2}) => PastSession(
  id: id,
  isbn: 'A',
  startedAt: DateTime(2026),
  endedAt: DateTime(2026),
  pausedMs: 0,
  mood: Mood.calm,
  dayPart: DayPart.night,
  ambientKey: 'rain',
  trackCount: trackCount,
);

class FakeRepo implements SessionRepository {
  final replays = <String, ({List<Track> music, Track? ambient})>{
    's1': (
      music: [track('a', 'ua'), track('b', 'ub')],
      ambient: track('r', 'ur'),
    ),
    's2': (music: [track('c', 'uc')], ambient: null),
  };

  /// 정해 두면 그 세션의 replayOf가 이 Completer를 기다린다
  final gates = <String, Completer<void>>{};

  @override
  Future<({List<Track> music, Track? ambient})> replayOf(PastSession s) async {
    await gates[s.id]?.future;
    return replays[s.id]!;
  }

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

class FakeSession extends SessionController {
  @override
  SessionState? build() => null;

  void open() => state = SessionState(
    row: SessionRow(
      id: 'open',
      isbn: 'A',
      startedAt: DateTime(2026),
      mood: Mood.calm,
      dayPart: DayPart.night,
      ambientKey: 'rain',
    ),
    book: MyBook(isbn: 'A', title: 'A', addedAt: DateTime(2026)),
  );
}

void main() {
  late FakePlayer music, ambient;
  late FakeRepo repo;
  late ProviderContainer c;

  ProviderContainer container() => ProviderContainer(
    overrides: [
      replayPlayersProvider.overrideWithValue((music: music, ambient: ambient)),
      sessionRepositoryProvider.overrideWithValue(repo),
      sessionControllerProvider.overrideWith(FakeSession.new),
    ],
  );

  setUp(() {
    music = FakePlayer();
    ambient = FakePlayer();
    repo = FakeRepo();
    c = container();
  });
  tearDown(() => c.dispose());

  /// 플레이어를 바꾼 뒤 컨테이너를 새로 만든다
  void rebuild() {
    c.dispose();
    c = container();
  }

  ReplayController replay() => c.read(replayProvider.notifier);

  test('곡을 순서대로 틀고 마지막 곡이 끝나면 멈춘다', () async {
    await replay().toggle(session('s1'));
    expect(c.read(replayProvider)?.track?.id, 'a');
    expect(music.playing, isTrue);
    expect(ambient.url, 'ur');
    expect(ambient.loop, LoopMode.one);
    expect(ambient.volume, 0.35);
    expect(ambient.playing, isTrue);
    music.complete();
    await pumpEventQueue();
    expect(c.read(replayProvider)?.track?.id, 'b');
    music.complete();
    await pumpEventQueue();
    expect(c.read(replayProvider), isNull);
    expect(music.playing, isFalse);
    expect(ambient.playing, isFalse);
  });

  test('재생 오류가 나면 다음 곡으로 넘어간다', () async {
    await replay().toggle(session('s1'));
    music.fail();
    await pumpEventQueue();
    expect(c.read(replayProvider)?.track?.id, 'b');
  });

  test('열리지 않는 곡은 건너뛰고, 전부 실패하면 멈춘다', () async {
    music = FakePlayer(failUrls: {'ua'});
    rebuild();
    await replay().toggle(session('s1'));
    expect(c.read(replayProvider)?.track?.id, 'b');

    music = FakePlayer(failUrls: {'ua', 'ub'});
    rebuild();
    await replay().toggle(session('s1'));
    expect(c.read(replayProvider), isNull);
    expect(ambient.playing, isFalse);
  });

  test('로드 실패가 스트림 오류로도 와도 한 곡만 넘어간다', () async {
    music = FakePlayer(failUrls: {'ub'}, failEmitsError: true);
    repo.replays['s1'] = (
      music: [track('a', 'ua'), track('b', 'ub'), track('c', 'uc')],
      ambient: null,
    );
    rebuild();
    final played = <String?>[];
    await replay().toggle(session('s1'));
    c.listen(replayProvider, (_, n) {
      if (n?.track != null) played.add(n!.track!.id);
    });
    music.complete();
    await pumpEventQueue();
    expect(c.read(replayProvider)?.track?.id, 'c');
    expect(music.url, 'uc');
    expect(played, ['c']);
  });

  test('환경음이 열리지 않아도 음악은 튼다', () async {
    ambient = FakePlayer(failUrls: {'ur'});
    rebuild();
    await replay().toggle(session('s1'));
    expect(c.read(replayProvider)?.track?.id, 'a');
    expect(music.playing, isTrue);
  });

  test('같은 세션을 다시 누르면 멈추고, 다른 세션을 누르면 바꿔 튼다', () async {
    await replay().toggle(session('s1'));
    await replay().toggle(session('s1'));
    expect(c.read(replayProvider), isNull);
    expect(music.playing, isFalse);
    expect(ambient.playing, isFalse);

    await replay().toggle(session('s1'));
    await replay().toggle(session('s2'));
    expect(c.read(replayProvider)?.sessionId, 's2');
    expect(c.read(replayProvider)?.track?.id, 'c');
    expect(ambient.playing, isFalse); // s2는 환경음이 없다
  });

  test('불러오는 중에 다른 세션을 누르면 앞의 것은 틀지 않는다', () async {
    final gate = repo.gates['s1'] = Completer<void>();
    final first = replay().toggle(session('s1'));
    expect(c.read(replayProvider)?.sessionId, 's1');
    await replay().toggle(session('s2'));
    gate.complete();
    await first;
    expect(c.read(replayProvider)?.sessionId, 's2');
    expect(music.url, 'uc');
    expect(ambient.playing, isFalse);
  });

  test('불러오는 중에 멈추면 아무것도 틀지 않는다', () async {
    final gate = repo.gates['s1'] = Completer<void>();
    final first = replay().toggle(session('s1'));
    await replay().stop();
    gate.complete();
    await first;
    expect(c.read(replayProvider), isNull);
    expect(music.playing, isFalse);
    expect(ambient.playing, isFalse);
  });

  test('세션이 열려 있으면 재생하지 않는다', () async {
    (c.read(sessionControllerProvider.notifier) as FakeSession).open();
    await replay().toggle(session('s1'));
    expect(c.read(replayProvider), isNull);
    expect(music.url, isNull);
  });

  test('재생 중에 세션이 시작되면 멈춘다', () async {
    await replay().toggle(session('s1'));
    (c.read(sessionControllerProvider.notifier) as FakeSession).open();
    await pumpEventQueue();
    expect(c.read(replayProvider), isNull);
    expect(music.playing, isFalse);
    expect(ambient.playing, isFalse);
  });

  group('ReplayButton', () {
    Widget app(PastSession s) => UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        home: Scaffold(body: ReplayButton(session: s)),
      ),
    );

    testWidgets('곡이 없는 세션은 버튼을 숨긴다', (t) async {
      await t.pumpWidget(app(session('s1', trackCount: 0)));
      expect(find.byIcon(Icons.play_arrow), findsNothing);
      expect(find.byIcon(Icons.stop), findsNothing);
    });

    testWidgets('누르면 멈춤 아이콘, 다시 누르면 재생 아이콘', (t) async {
      await t.pumpWidget(app(session('s1')));
      await t.tap(find.byIcon(Icons.play_arrow));
      await t.pump();
      expect(find.byIcon(Icons.stop), findsOneWidget);
      await t.tap(find.byIcon(Icons.stop));
      await t.pump();
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      expect(music.playing, isFalse);
    });

    testWidgets('세션이 열려 있으면 재생하지 않고 이유를 알린다', (t) async {
      (c.read(sessionControllerProvider.notifier) as FakeSession).open();
      await t.pumpWidget(app(session('s1')));
      await t.tap(find.byType(IconButton));
      await t.pump();
      expect(find.text('읽는 중에는 다시 들을 수 없어요'), findsOneWidget);
      expect(c.read(replayProvider), isNull);
    });

    testWidgets('버튼이 사라지면 재생을 멈춘다', (t) async {
      await t.pumpWidget(app(session('s1')));
      await t.tap(find.byIcon(Icons.play_arrow));
      await t.pump();
      await t.pumpWidget(
        UncontrolledProviderScope(container: c, child: const SizedBox()),
      );
      expect(c.read(replayProvider), isNull);
      expect(music.playing, isFalse);
    });

    testWidgets('재생 중인 버튼은 스크롤로 멀어져도 유지된다', (t) async {
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            home: Scaffold(
              body: ListView(
                children: [
                  ReplayButton(session: session('s1')),
                  for (var i = 0; i < 50; i++) const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ),
      );
      await t.tap(find.byIcon(Icons.play_arrow));
      await t.pump();
      await t.drag(find.byType(ListView), const Offset(0, -3000));
      await t.pump();
      expect(find.byType(ReplayButton, skipOffstage: false), findsOneWidget);
      expect(c.read(replayProvider)?.sessionId, 's1');
      expect(music.playing, isTrue);
    });

    testWidgets('앱이 백그라운드로 가면 재생을 멈춘다', (t) async {
      await t.pumpWidget(app(session('s1')));
      await t.tap(find.byIcon(Icons.play_arrow));
      await t.pump();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await t.pump();
      expect(c.read(replayProvider), isNull);
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
  });
}
