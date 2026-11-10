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

  @override
  Future<SessionRow?> openSession() async => openRow;
  @override
  Future<MyBook?> book(String isbn) async => MyBook(isbn: isbn, title: isbn);
  @override
  Future<List<Track>> catalog() async => const [];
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
  }) async {
    calls.add('create $isbn');
    throw StateError('열린 세션이 있으면 새로 만들면 안 된다');
  }

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

void main() {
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
        .begin(const MyBook(isbn: 'B', title: 'B'));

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
      n.restore(openRow, const MyBook(isbn: 'A', title: 'A')),
      n.begin(const MyBook(isbn: 'B', title: 'B')),
    ]);

    expect(repo.calls, isEmpty);
    expect(c.read(sessionControllerProvider)?.row.id, 'open-A');
  });
}
