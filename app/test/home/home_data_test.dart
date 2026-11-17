import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/home/home_data.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

PastSession session(DateTime start, DateTime end, {int pausedMs = 0}) =>
    PastSession(
      id: 's',
      isbn: 'a',
      startedAt: start,
      endedAt: end,
      pausedMs: pausedMs,
      mood: Mood.calm,
      dayPart: DayPart.day,
      ambientKey: 'k',
      trackCount: 0,
    );

void main() {
  test('progressLabel', () {
    MyBook b(int cur, int? pages) => MyBook(
      isbn: 'a',
      title: 't',
      addedAt: DateTime(2026),
      currentPage: cur,
      pages: pages,
    );
    expect(progressLabel(b(0, 320)), '아직 시작 전');
    expect(progressLabel(b(158, null)), 'p.158');
    expect(progressLabel(b(158, 320)), 'p.158 / 320');
    expect(progressValue(b(158, null)), isNull);
    expect(progressValue(b(400, 320)), 1.0);
  });

  test('grassDays: 12주, 일요일 시작, 오늘이 든 주의 토요일까지', () {
    final days = grassDays(DateTime(2026, 11, 17, 21));
    expect(days.length, 84);
    expect(days.first, DateTime(2026, 8, 30));
    expect(days.last, DateTime(2026, 11, 21));
    expect(grassDays(DateTime(2026, 11, 22)).first.weekday, DateTime.sunday);
    expect(grassDays(DateTime(2026, 11, 21)).last, DateTime(2026, 11, 21));
  });

  test('dailyRead는 시작일에 합산', () {
    final m = dailyRead([
      session(DateTime(2026, 11, 17, 23, 30), DateTime(2026, 11, 18, 1)),
      session(DateTime(2026, 11, 17, 9), DateTime(2026, 11, 17, 9, 10)),
    ]);
    expect(m[DateTime(2026, 11, 17)], const Duration(minutes: 100));
    expect(m.containsKey(DateTime(2026, 11, 18)), isFalse);
  });

  test('grassLevel 경계', () {
    expect([0, 30, 31, 60, 61].map((m) => grassLevel(Duration(minutes: m))), [
      0,
      1,
      2,
      2,
      3,
    ]);
  });
}
