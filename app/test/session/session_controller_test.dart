import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show LoopMode, ProcessingState;
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/session/session_controller.dart';
import 'package:sararak/features/session/session_local.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/location_weather.dart';
import 'package:sararak/features/sound/session_audio.dart';
import 'package:sararak/features/sound/sound_types.dart';

import '../fakes.dart';

class SilentPlayer implements Player {
  @override
  Future<void> setUrl(String u) async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> setVolume(double v) async {}
  @override
  Future<void> setLoopMode(LoopMode m) async {}
  @override
  Stream<ProcessingState> get processingStateStream => const Stream.empty();
}

final openRow = SessionRow(
  id: 'open-A',
  isbn: 'A',
  startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
  mood: Mood.calm,
  dayPart: DayPart.night,
  ambientKey: 'rain',
);

/// 음원을 여는 동안 [onOpen]을 부른다
class OpeningPlayer extends SilentPlayer {
  OpeningPlayer(this.onOpen);
  final void Function() onOpen;
  @override
  Future<void> setUrl(String u) async => onOpen();
}

class FakeRepo implements SessionRepository {
  final calls = <String>[];
  SessionRow? open = openRow;
  String? createdAmbientId;
  bool failSetPaused = false;
  Weather? weatherSet;

  @override
  Future<void> setWeather(String id, Weather w) async => weatherSet = w;

  @override
  Future<void> setPaused(
    String id, {
    DateTime? pausedAt,
    required int pausedMs,
  }) async {
    if (failSetPaused) throw Exception('offline');
  }

  @override
  Future<void> appendTrack(
    String sessionId,
    int position,
    String trackId,
  ) async {}
  List<Track> tracks = const [];

  @override
  Future<SessionRow?> openSession() async => open;
  @override
  Future<DateTime?> lastPlayedAt(String id) async => null;
  @override
  Future<MyBook?> book(String isbn) async =>
      MyBook(isbn: isbn, title: isbn, addedAt: DateTime(2026));
  @override
  Future<List<Track>> catalog() async => tracks;
  @override
  Future<int> nextPosition(String id) async => 0;
  @override
  Future<SessionRow> createSession({
    required String isbn,
    required int startPage,
    required Mood mood,
    required Weather? weather,
    required DayPart part,
    required String ambientKey,
    required String? ambientId,
  }) async {
    calls.add('create $isbn');
    if (open != null) throw StateError('열린 세션이 있으면 새로 만들면 안 된다');
    createdAmbientId = ambientId;
    return SessionRow(
      id: 'new',
      isbn: isbn,
      startedAt: DateTime.now(),
      mood: mood,
      dayPart: part,
      ambientKey: ambientKey,
      ambientId: ambientId,
    );
  }

  @override
  Future<List<({Mood mood, bool liked})>> myRatings() async => const [];

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('begin은 고른 환경음 id를 createSession에 넘긴다', () async {
    final repo = FakeRepo()
      ..open = null
      ..tracks = [
        for (final k in [
          'rain',
          'fireplace',
          'wind',
          'cafe',
          'birds',
          'crickets',
        ])
          Track(
            id: 'a-$k',
            kind: 'ambient',
            title: '환경음 $k',
            url: 'u',
            moods: [k],
          ),
      ];
    final c = ProviderContainer(
      overrides: [
        sessionRepositoryProvider.overrideWithValue(repo),
        sessionAudioProvider.overrideWithValue(
          SessionAudio(music: SilentPlayer(), ambient: SilentPlayer()),
        ),
      ],
    );
    addTearDown(c.dispose);

    await c
        .read(sessionControllerProvider.notifier)
        .begin(MyBook(isbn: 'B', title: 'B', addedAt: DateTime(2026)));

    final title = c.read(sessionControllerProvider)?.ambientTitle;
    final picked = repo.tracks.firstWhere((t) => t.id == repo.createdAmbientId);
    expect(title, picked.label);
    expect(title, isNot(contains('환경음'))); // 원제가 아니라 한국어 이름
  });
  test('음원을 여는 사이에 늦게 온 날씨도 세션에 남긴다', () async {
    final weather = WeatherCache(() async => null);
    final repo = FakeRepo()
      ..open = null
      ..tracks = [
        const Track(id: 'm', kind: 'music', title: 'm', url: 'u', moods: []),
      ];
    final c = ProviderContainer(
      overrides: [
        sessionRepositoryProvider.overrideWithValue(repo),
        sessionLocalProvider.overrideWithValue(MemStore()),
        weatherCacheProvider.overrideWithValue(weather),
        sessionAudioProvider.overrideWithValue(
          SessionAudio(
            music: OpeningPlayer(() => weather.arrived(Weather.rain)),
            ambient: SilentPlayer(),
          ),
        ),
      ],
    );
    addTearDown(c.dispose);

    await c
        .read(sessionControllerProvider.notifier)
        .begin(MyBook(isbn: 'B', title: 'B', addedAt: DateTime(2026)));
    await pumpEventQueue();

    expect(repo.weatherSet, Weather.rain);
    expect(c.read(sessionControllerProvider)?.row.weather, Weather.rain);
  });
  test('열린 세션이 있으면 다른 책을 눌러도 새 세션을 만들지 않고 이어간다', () async {
    final repo = FakeRepo();
    final c = ProviderContainer(
      overrides: [
        sessionRepositoryProvider.overrideWithValue(repo),
        sessionAudioProvider.overrideWithValue(
          SessionAudio(music: SilentPlayer(), ambient: SilentPlayer()),
        ),
      ],
    );
    addTearDown(c.dispose);

    await c
        .read(sessionControllerProvider.notifier)
        .begin(MyBook(isbn: 'B', title: 'B', addedAt: DateTime(2026)));

    expect(repo.calls, isEmpty);
    expect(c.read(sessionControllerProvider)?.row.id, 'open-A');
    expect(c.read(sessionControllerProvider)?.book.isbn, 'A');
  });

  test('12시간 넘은 열린 세션은 이어 열지 않고 기기에 적던 값과 함께 끝내기로', () async {
    final started = DateTime.now().subtract(const Duration(hours: 20));
    final repo = FakeRepo()
      ..open = SessionRow(
        id: 'open-A',
        isbn: 'A',
        startedAt: started,
        mood: Mood.calm,
        dayPart: DayPart.night,
        ambientKey: 'rain',
      );
    final store = MemStore()
      ..v = const LocalSession(id: 'open-A', endPage: 42, liked: true);
    final c = ProviderContainer(
      overrides: [
        sessionRepositoryProvider.overrideWithValue(repo),
        sessionLocalProvider.overrideWithValue(store),
        sessionAudioProvider.overrideWithValue(
          SessionAudio(music: SilentPlayer(), ambient: SilentPlayer()),
        ),
      ],
    );
    addTearDown(c.dispose);

    final stale = await c
        .read(sessionControllerProvider.notifier)
        .begin(MyBook(isbn: 'B', title: 'B', addedAt: DateTime(2026)));

    expect(c.read(sessionControllerProvider), isNull);
    expect(repo.calls, isEmpty);
    expect(stale?.row.id, 'open-A');
    // 곡 기록이 없으면 시작 + 1분에 끝난 것으로
    expect(stale?.endedAt, started.add(const Duration(minutes: 1)));
    expect((stale?.endPage, stale?.liked), (42, true));
  });

  test('복구와 시작이 겹쳐도 한 번만 시작한다', () async {
    final repo = FakeRepo();
    final c = ProviderContainer(
      overrides: [
        sessionRepositoryProvider.overrideWithValue(repo),
        sessionAudioProvider.overrideWithValue(
          SessionAudio(music: SilentPlayer(), ambient: SilentPlayer()),
        ),
      ],
    );
    addTearDown(c.dispose);
    final n = c.read(sessionControllerProvider.notifier);

    await Future.wait([
      n.restore(
        openRow,
        MyBook(isbn: 'A', title: 'A', addedAt: DateTime(2026)),
      ),
      n.begin(MyBook(isbn: 'B', title: 'B', addedAt: DateTime(2026))),
    ]);

    expect(repo.calls, isEmpty);
    expect(c.read(sessionControllerProvider)?.row.id, 'open-A');
  });

  test('restore는 row.ambientId의 음원을 쓴다', () async {
    Track amb(String id, String key) =>
        Track(id: id, kind: 'ambient', title: id, url: 'u', moods: [key]);
    final repo = FakeRepo()..tracks = [amb('r1', 'rain'), amb('r2', 'wind')];
    final c = ProviderContainer(
      overrides: [
        sessionRepositoryProvider.overrideWithValue(repo),
        sessionAudioProvider.overrideWithValue(
          SessionAudio(music: SilentPlayer(), ambient: SilentPlayer()),
        ),
      ],
    );
    addTearDown(c.dispose);

    await c
        .read(sessionControllerProvider.notifier)
        .restore(
          SessionRow(
            id: 'open-A',
            isbn: 'A',
            startedAt: DateTime.now(),
            mood: Mood.calm,
            dayPart: DayPart.night,
            ambientKey: 'rain',
            ambientId: 'r2',
          ),
          MyBook(isbn: 'A', title: 'A', addedAt: DateTime(2026)),
        );

    expect(c.read(sessionControllerProvider)?.ambientTitle, '바람 소리');
  });

  group('기기 기록', () {
    late FakeRepo repo;
    late MemStore store;
    late FakePlayer music, ambient;
    late ProviderContainer c;
    final book = MyBook(isbn: 'A', title: 'A', addedAt: DateTime(2026));

    setUp(() {
      repo = FakeRepo()
        ..tracks = [
          const Track(
            id: 'm',
            kind: 'music',
            title: 'm',
            url: 'um',
            moods: ['calm'],
          ),
          const Track(
            id: 'r',
            kind: 'ambient',
            title: 'r',
            url: 'ur',
            moods: ['rain'],
          ),
        ];
      store = MemStore();
      music = FakePlayer();
      ambient = FakePlayer();
      c = ProviderContainer(
        overrides: [
          sessionRepositoryProvider.overrideWithValue(repo),
          sessionLocalProvider.overrideWithValue(store),
          sessionAudioProvider.overrideWithValue(
            SessionAudio(music: music, ambient: ambient),
          ),
        ],
      );
      addTearDown(c.dispose);
    });

    test('꺼둔 음악과 환경음은 앱을 다시 켜도 꺼진 채 복구된다', () async {
      final n = c.read(sessionControllerProvider.notifier);
      await n.restore(openRow, book);
      await n.toggleMusic();
      await n.toggleAmbient();
      await n.stop();
      await n.restore(openRow, book);
      final s = c.read(sessionControllerProvider)!;
      expect((s.musicOn, s.ambientOn), (false, false));
      expect((music.playing, ambient.playing), (false, false));
    });

    test('멈춘 채 꺼진 세션은 소리 없이 복구된다', () async {
      final n = c.read(sessionControllerProvider.notifier);
      final paused = openRow.copyWith(pausedMs: 0, pausedAt: DateTime.now());
      final played = <bool>[];
      ambient.onPlay = () => played.add(true);
      await n.restore(paused, book);
      expect(played, isEmpty);
      expect(music.playing, isFalse);
    });

    test('서버에 멈춤을 못 남겨도 예외 없이 기기에 남는다', () async {
      repo.failSetPaused = true;
      final n = c.read(sessionControllerProvider.notifier);
      await n.restore(openRow, book);
      await n.togglePause();
      expect(store.v?.pausedAt, isNotNull);
      expect(c.read(sessionControllerProvider)!.paused, isTrue);
    });

    test('읽기 끝내기는 끝낸 시각을 기기에 남겨 저장이 실패해도 시간이 흐르지 않는다', () async {
      final n = c.read(sessionControllerProvider.notifier);
      await n.restore(openRow, book);
      final args = await n.end();
      expect(store.v?.pausedAt, args!.endedAt);
      expect(store.v!.applyTo(openRow).pausedAt, args.endedAt);
    });
  });
}

class MemStore extends SessionLocalStore {
  LocalSession? v;
  @override
  Future<LocalSession?> read() async => v;
  @override
  Future<void> write(LocalSession? s) async => v = s;
}
