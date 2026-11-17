import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show LoopMode, ProcessingState;
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/session/session_controller.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/session_audio.dart';
import 'package:sararak/features/sound/sound_types.dart';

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

class FakeRepo implements SessionRepository {
  final calls = <String>[];
  SessionRow? open = openRow;
  String? createdAmbientId;
  List<Track> tracks = const [];

  @override
  Future<SessionRow?> openSession() async => open;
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
    expect(repo.createdAmbientId, isNotNull);
    expect(title, '환경음 ${repo.createdAmbientId!.substring(2)}');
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
    Track rain(String id, String title) =>
        Track(id: id, kind: 'ambient', title: title, url: 'u', moods: ['rain']);
    final repo = FakeRepo()
      ..tracks = [rain('r1', '빗소리 1'), rain('r2', '빗소리 2')];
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

    expect(c.read(sessionControllerProvider)?.ambientTitle, '빗소리 2');
  });
}
