import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/session/end_input.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

class FakeRepo implements SessionRepository {
  final calls = <String>[];

  @override
  Future<void> discard(String id) async => calls.add('discard');
  @override
  Future<void> finish(
    String id, {
    required DateTime endedAt,
    required int pausedMs,
    int? endPage,
    bool? liked,
  }) async {
    calls.add('finish');
    finishedPausedMs = pausedMs;
  }

  int? finishedPausedMs;
  @override
  Future<void> setCurrentPage(String isbn, int page) async =>
      calls.add('setCurrentPage $page');
  @override
  Future<void> markFinished(String isbn) async => calls.add('markFinished');
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

final t0 = DateTime.utc(2026, 11, 10, 20);

SessionRow rowStartedAt(DateTime t, {int pausedMs = 0}) => SessionRow(
  id: 's',
  isbn: '9788954651135',
  startedAt: t,
  pausedMs: pausedMs,
  mood: Mood.calm,
  dayPart: DayPart.night,
  ambientKey: 'rain',
);

MyBook book({int? pages}) => MyBook(
  isbn: '9788954651135',
  title: 'T',
  pages: pages,
  addedAt: DateTime(2026),
);

void main() {
  test('parseEndPage', () {
    expect(parseEndPage(''), isNull);
    expect(parseEndPage('abc'), isNull);
    expect(parseEndPage('-3'), isNull);
    expect(parseEndPage('158', totalPages: 280), 158);
    expect(parseEndPage('300', totalPages: 280), 280);
    expect(parseEndPage('40', totalPages: 280), 40); // 시작 페이지보다 작아도 저장
    expect(parseEndPage(' 12 '), 12);
  });

  test('1분 미만이면 세션은 지우고 페이지는 반영한다', () async {
    final repo = FakeRepo();
    final done = await saveSession(
      repo: repo,
      row: rowStartedAt(t0),
      book: book(pages: 280),
      endedAt: t0.add(const Duration(seconds: 59)),
      endPage: 120,
    );
    expect(repo.calls, ['discard', 'setCurrentPage 120']);
    expect(done, isFalse);
  });

  test('1분 미만이어도 마지막 페이지면 완독 처리', () async {
    final repo = FakeRepo();
    final done = await saveSession(
      repo: repo,
      row: rowStartedAt(t0),
      book: book(pages: 280),
      endedAt: t0.add(const Duration(seconds: 59)),
      endPage: 280,
    );
    expect(repo.calls, ['discard', 'setCurrentPage 280', 'markFinished']);
    expect(done, isTrue);
  });

  test('멈춘 시간을 빼고 1분 미만이면 지운다', () async {
    final repo = FakeRepo();
    await saveSession(
      repo: repo,
      row: rowStartedAt(t0, pausedMs: 5 * 60000),
      book: book(pages: 280),
      endedAt: t0.add(const Duration(minutes: 5, seconds: 30)),
    );
    expect(repo.calls, ['discard']);
  });

  test('마지막 페이지면 완독 처리', () async {
    final repo = FakeRepo();
    final done = await saveSession(
      repo: repo,
      row: rowStartedAt(t0),
      book: book(pages: 280),
      endedAt: t0.add(const Duration(minutes: 30)),
      endPage: 280,
    );
    expect(repo.calls, ['finish', 'setCurrentPage 280', 'markFinished']);
    expect(done, isTrue);
  });

  test('페이지 없이 저장하면 시간만', () async {
    final repo = FakeRepo();
    final done = await saveSession(
      repo: repo,
      row: rowStartedAt(t0),
      book: book(pages: 280),
      endedAt: t0.add(const Duration(minutes: 30)),
    );
    expect(repo.calls, ['finish']);
    expect(done, isFalse);
  });

  test('전체 페이지를 모르면 완독 처리하지 않는다', () async {
    final repo = FakeRepo();
    final done = await saveSession(
      repo: repo,
      row: rowStartedAt(t0),
      book: book(),
      endedAt: t0.add(const Duration(minutes: 30)),
      endPage: 999,
    );
    expect(repo.calls, ['finish', 'setCurrentPage 999']);
    expect(done, isFalse);
  });

  test('끝낼 때 화면에서 쓴 멈춘 시간을 함께 저장한다', () async {
    final repo = FakeRepo();
    await saveSession(
      repo: repo,
      row: rowStartedAt(t0, pausedMs: 7 * 60000),
      book: book(pages: 280),
      endedAt: t0.add(const Duration(minutes: 30)),
    );
    expect(repo.finishedPausedMs, 7 * 60000);
  });
}
