import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/library/library_data.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

MyBook _b(String i, {DateTime? done}) =>
    MyBook(isbn: i, title: i, addedAt: DateTime(2026), finishedAt: done);

PastSession _s(
  String id, {
  required DateTime startedAt,
  Duration len = const Duration(minutes: 30),
  bool? liked,
  Weather? weather,
}) => PastSession(
  id: id,
  isbn: 'A',
  startedAt: startedAt,
  endedAt: startedAt.add(len),
  pausedMs: 0,
  mood: Mood.calm,
  dayPart: DayPart.day,
  ambientKey: 'rain',
  trackCount: 0,
  liked: liked,
  weather: weather,
);

void main() {
  test('sortFinished는 완독만 최근 완독 순', () {
    final r = sortFinished([
      _b('reading'),
      _b('old', done: DateTime(2026, 1)),
      _b('new', done: DateTime(2026, 11)),
    ]);
    expect([for (final b in r) b.isbn], ['new', 'old']);
    expect(sortFinished(const []), isEmpty);
  });

  test('bookStats는 세션 수와 읽은 시간 합', () {
    final stats = bookStats([
      _s('a', startedAt: DateTime(2026, 11, 1)),
      _s(
        'b',
        startedAt: DateTime(2026, 11, 2),
        len: const Duration(minutes: 80),
      ),
    ]);
    expect(stats.count, 2);
    expect(stats.total, const Duration(minutes: 110));
    expect(bookStats(const []).count, 0);
    expect(bookStats(const []).total, Duration.zero);
  });

  test('representative는 좋아요 중 가장 늦은 세션, 없으면 null', () {
    expect(representative(const []), isNull);
    expect(
      representative([_s('a', startedAt: DateTime(2026, 11, 1), liked: false)]),
      isNull,
    );
    final r = representative([
      _s('early', startedAt: DateTime(2026, 11, 1), liked: true),
      _s('late', startedAt: DateTime(2026, 11, 5), liked: true),
      _s('latest-unliked', startedAt: DateTime(2026, 11, 9), liked: false),
    ]);
    expect(r?.id, 'late');
  });

  test('soundtrackStrip은 시작 순, flex는 분 단위(최소 1), 색은 날씨', () {
    final strip = soundtrackStrip([
      _s('late', startedAt: DateTime(2026, 11, 5), weather: Weather.rain),
      _s(
        'short',
        startedAt: DateTime(2026, 11, 1),
        len: const Duration(seconds: 30),
        weather: Weather.snow,
      ),
      _s(
        'long',
        startedAt: DateTime(2026, 11, 3),
        len: const Duration(minutes: 80),
      ),
    ]);
    expect(strip.length, 3);
    expect(strip[0].flex, 1);
    expect(strip[0].color, weatherColor(Weather.snow));
    expect(strip[1].flex, 80);
    expect(strip[1].color, weatherColor(null));
    expect(strip[2].flex, 30);
    expect(strip[2].color, weatherColor(Weather.rain));
    expect(soundtrackStrip(const []), isEmpty);
  });

  test('weatherColor는 날씨별 고정 색과 null 색', () {
    expect(weatherColor(Weather.clear), const Color(0xFFF2C14E));
    expect(weatherColor(Weather.cloudy), const Color(0xFF9AA5B1));
    expect(weatherColor(Weather.rain), const Color(0xFF5B7DB1));
    expect(weatherColor(Weather.snow), const Color(0xFFDCE6F0));
    expect(weatherColor(null), const Color(0xFFBDBDBD));
  });

  test('soundtrackSummary는 많은 날씨부터 횟수를 센다', () {
    final t = DateTime(2026);
    expect(
      soundtrackSummary([
        _s('1', startedAt: t, weather: Weather.rain),
        _s('2', startedAt: t, weather: Weather.clear),
        _s('3', startedAt: t, weather: Weather.clear),
        _s('4', startedAt: t),
      ]),
      '맑음 2회, 비 1회, 날씨 모름 1회',
    );
  });
}
