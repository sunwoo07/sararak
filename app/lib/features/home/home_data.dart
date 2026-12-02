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

/// 이번 달을 포함한 최근 3개월, 오래된 달부터. offset은 1일의 요일(일요일=0)이라
/// d일은 열 offset + d - 1에 놓여 같은 열이 늘 같은 요일이 된다.
List<({DateTime month, int offset, int days})> grassMonths(DateTime today) => [
  for (var k = 2; k >= 0; k--)
    (
      month: DateTime(today.year, today.month - k),
      offset: DateTime(today.year, today.month - k).weekday % 7,
      days: DateTime(today.year, today.month - k + 1, 0).day,
    ),
];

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

/// 세션이 열린 책이 있으면 맨 앞(이어 읽기 카드)으로. lastReadAt은 세션이 끝나야 생긴다.
List<MyBook> readingFirst(List<MyBook> books, String? isbn) {
  final i = books.indexWhere((b) => b.isbn == isbn);
  return i <= 0 ? books : [books[i], ...books.take(i), ...books.skip(i + 1)];
}
