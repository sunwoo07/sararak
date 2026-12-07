import '../library/book_repository.dart';
import 'session_clock.dart';
import 'session_repository.dart';

/// 끝내기 화면에 넘기는 값. 오래된 세션 복구로 오면 endedAt이 정해져 있다.
class EndArgs {
  const EndArgs({
    required this.row,
    required this.book,
    required this.endedAt,
    this.trackTitle,
    this.coverUrl,
    this.ambientTitle,
    this.next,
    this.endPage,
    this.liked,
  });

  final SessionRow row;
  final MyBook book;
  final DateTime endedAt;
  final String? trackTitle, coverUrl, ambientTitle;

  /// 끝낸 뒤 바로 시작할 책(다른 책을 누르고 "끝내고 시작"을 고른 경우)
  final String? next;

  /// 저장에 실패하고 나갔다 돌아온 경우 그때 적던 값
  final int? endPage;
  final bool? liked;

  EndArgs withNext(String isbn) => EndArgs(
    row: row,
    book: book,
    endedAt: endedAt,
    trackTitle: trackTitle,
    coverUrl: coverUrl,
    ambientTitle: ambientTitle,
    next: isbn,
    endPage: endPage,
    liked: liked,
  );

  Duration get readDuration => readTime(
    startedAt: row.startedAt,
    pausedMs: row.pausedMs,
    pausedAt: row.pausedAt,
    now: endedAt,
  );
}

/// 빈칸, 숫자 아님, 음수는 null. 전체 페이지보다 크면 전체 페이지.
int? parseEndPage(String text, {int? totalPages}) {
  final n = int.tryParse(text.trim());
  if (n == null || n < 0) return null;
  return totalPages != null && n > totalPages ? totalPages : n;
}

/// 1분 미만이면 세션은 지우고 페이지만 반영한다. 마지막 페이지면 완독 처리하고 true.
Future<bool> saveSession({
  required SessionRepository repo,
  required SessionRow row,
  required MyBook book,
  required DateTime endedAt,
  int? endPage,
  bool? liked,
}) async {
  final read = readTime(
    startedAt: row.startedAt,
    pausedMs: row.pausedMs,
    pausedAt: row.pausedAt,
    now: endedAt,
  );
  if (read < minSession) {
    await repo.discard(row.id);
  } else {
    await repo.finish(
      row.id,
      endedAt: endedAt,
      pausedMs: row.pausedMs,
      endPage: endPage,
      liked: liked,
    );
  }
  if (endPage == null) return false;
  final pages = book.pages;
  if (pages == null || endPage < pages) {
    await repo.setCurrentPage(book.isbn, endPage);
    return false;
  }
  await repo.markFinished(book);
  return true;
}
