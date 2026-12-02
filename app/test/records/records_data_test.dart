import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/records/records_data.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

PastSession s(
  String id,
  DateTime start,
  int minutes, {
  Weather? weather,
  int? startPage,
  int? endPage,
}) => PastSession(
  id: id,
  isbn: 'A',
  startedAt: start,
  endedAt: start.add(Duration(minutes: minutes)),
  pausedMs: 0,
  mood: Mood.calm,
  dayPart: DayPart.night,
  ambientKey: 'rain',
  trackCount: 1,
  weather: weather,
  startPage: startPage,
  endPage: endPage,
);

void main() {
  test('monthCells', () {
    final nov = monthCells(DateTime(2026, 11)); // 11/1 일요일
    expect(nov.first, DateTime(2026, 11, 1));
    expect(nov.length % 7, 0);
    final feb = monthCells(DateTime(2026, 2)); // 2/1 일요일, 28일
    expect(feb.length, 28);
    final dec = monthCells(DateTime(2026, 12)); // 12/1 화요일
    expect(dec.take(2), [null, null]);
    expect(dec[2], DateTime(2026, 12, 1));
    expect(dec.length, 35);
    expect(dec.last, isNull);
  });

  test('dayMarks는 가장 오래 읽은 세션의 날씨', () {
    final marks = dayMarks([
      s('a', DateTime(2026, 11, 3, 9), 10, weather: Weather.rain),
      s('b', DateTime(2026, 11, 3, 21), 50),
      s('c', DateTime(2026, 11, 5, 8), 30, weather: Weather.clear),
    ]);
    expect(marks[DateTime(2026, 11, 3)], ReadDay(null, DayPart.night));
    expect(marks[DateTime(2026, 11, 5)], ReadDay(Weather.clear, DayPart.night));
    expect(marks.length, 2);
  });

  test('sessionsOn은 그날 세션을 시작 시각 오름차순으로', () {
    final late = s('late', DateTime(2026, 11, 3, 21), 5);
    final early = s('early', DateTime(2026, 11, 3, 9), 5);
    final other = s('other', DateTime(2026, 11, 4, 9), 5);
    expect(sessionsOn([late, other, early], DateTime(2026, 11, 3)), [
      early,
      late,
    ]);
  });

  test('pageRange', () {
    final t = DateTime(2026);
    expect(pageRange(s('a', t, 1, startPage: 120, endPage: 158)), 'p.120→158');
    expect(pageRange(s('a', t, 1, startPage: 120)), isNull);
    expect(pageRange(s('a', t, 1)), isNull);
  });

  test('canGoNext', () {
    final today = DateTime(2026, 11, 17);
    expect(canGoNext(DateTime(2026, 11), today), isFalse);
    expect(canGoNext(DateTime(2026, 10), today), isTrue);
    expect(canGoNext(DateTime(2025, 12), today), isTrue);
  });
}
