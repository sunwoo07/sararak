import '../session/session_repository.dart';
import '../sound/sound_types.dart';

/// 일요일 시작 7열 달력 칸. 1일 앞과 말일 뒤는 null.
List<DateTime?> monthCells(DateTime month) {
  final days = DateTime(month.year, month.month + 1, 0).day;
  final lead = DateTime(month.year, month.month).weekday % 7;
  final cells = <DateTime?>[
    for (var i = 0; i < lead; i++) null,
    for (var d = 1; d <= days; d++) DateTime(month.year, month.month, d),
  ];
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  return cells;
}

class ReadDay {
  const ReadDay(this.weather, [this.dayPart = DayPart.day]);
  final Weather? weather;
  final DayPart dayPart;

  @override
  bool operator ==(Object other) =>
      other is ReadDay && other.weather == weather && other.dayPart == dayPart;

  @override
  int get hashCode => Object.hash(weather, dayPart);
}

DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// 키는 세션 시작일(기기 현지 0시). 그날 가장 오래 읽은 세션의 날씨.
Map<DateTime, ReadDay> dayMarks(Iterable<PastSession> sessions) {
  final longest = <DateTime, PastSession>{};
  for (final s in sessions) {
    final k = _dayOf(s.startedAt);
    final cur = longest[k];
    if (cur == null || s.readTime > cur.readTime) longest[k] = s;
  }
  return longest.map((k, s) => MapEntry(k, ReadDay(s.weather, s.dayPart)));
}

List<PastSession> sessionsOn(Iterable<PastSession> sessions, DateTime day) {
  final k = _dayOf(day);
  return sessions.where((s) => _dayOf(s.startedAt) == k).toList()
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
}

String? pageRange(PastSession s) => s.startPage == null || s.endPage == null
    ? null
    : 'p.${s.startPage}→${s.endPage}';

bool canGoNext(DateTime month, DateTime today) => DateTime(
  month.year,
  month.month,
).isBefore(DateTime(today.year, today.month));
