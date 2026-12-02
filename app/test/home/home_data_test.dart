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

  test('grassMonths: 최근 3개월, 1일 요일만큼 앞 칸', () {
    final m = grassMonths(DateTime(2026, 11, 17, 21));
    expect(m.map((e) => e.month), [
      DateTime(2026, 9),
      DateTime(2026, 10),
      DateTime(2026, 11),
    ]);
    expect(m.map((e) => e.offset), [2, 4, 0]); // 9/1 화, 10/1 목, 11/1 일
    expect(m.map((e) => e.days), [30, 31, 30]);
    expect(grassMonths(DateTime(2027, 1, 5)).first.month, DateTime(2026, 11));
    expect(grassMonths(DateTime(2028, 3, 1))[1].days, 29);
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

  test('세션이 열린 책이 맨 앞으로', () {
    MyBook b(String i) => MyBook(isbn: i, title: i, addedAt: DateTime(2026));
    final books = [b('a'), b('b'), b('c')];
    expect(readingFirst(books, 'c').map((e) => e.isbn), ['c', 'a', 'b']);
    expect(readingFirst(books, 'a'), same(books));
    expect(readingFirst(books, null), same(books));
    expect(readingFirst(books, 'x'), same(books));
  });
}
