import '../library/book_repository.dart';
import '../session/session_repository.dart';

String progressLabel(MyBook b) {
  if (b.currentPage == 0) return '아직 시작 전';
  return b.pages == null
      ? 'p.${b.currentPage}'
      : 'p.${b.currentPage} / ${b.pages}';
}

double? progressValue(MyBook b) =>
    b.pages == null ? null : (b.currentPage / b.pages!).clamp(0, 1).toDouble();

/// 오늘이 든 주의 일요일에서 11주 전 일요일부터 그 주 토요일까지 84일.
List<DateTime> grassDays(DateTime today) {
  // DateTime 생성자로 일수를 더해 DST와 무관하게 날짜만 다룬다.
  final sunday = DateTime(
    today.year,
    today.month,
    today.day - today.weekday % 7 - 77,
  );
  return [
    for (var i = 0; i < 84; i++)
      DateTime(sunday.year, sunday.month, sunday.day + i),
  ];
}

Map<DateTime, Duration> dailyRead(Iterable<PastSession> s) {
  final m = <DateTime, Duration>{};
  for (final p in s) {
    final d = DateTime(p.startedAt.year, p.startedAt.month, p.startedAt.day);
    m[d] = (m[d] ?? Duration.zero) + p.readTime;
  }
  return m;
}

int grassLevel(Duration d) {
  if (d <= Duration.zero) return 0;
  if (d <= const Duration(minutes: 30)) return 1;
  return d <= const Duration(minutes: 60) ? 2 : 3;
}
