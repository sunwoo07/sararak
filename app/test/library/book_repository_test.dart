import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/book_repository.dart';

MyBook _b(String i, {DateTime? added, DateTime? last, DateTime? done}) =>
    MyBook(
      isbn: i,
      title: i,
      addedAt: added ?? DateTime(2026),
      lastReadAt: last,
      finishedAt: done,
    );

void main() {
  test('withLastRead는 책마다 가장 늦은 종료 시각', () {
    final r = withLastRead(
      [_b('A'), _b('B')],
      [
        (isbn: 'A', endedAt: DateTime(2026, 11, 1)),
        (isbn: 'A', endedAt: DateTime(2026, 11, 5)),
      ],
    );
    expect(r[0].lastReadAt, DateTime(2026, 11, 5));
    expect(r[1].lastReadAt, isNull);
  });

  test('sortReading: 최근 읽은 순, 안 읽은 책은 최근 추가 순, 완독 제외', () {
    final r = sortReading([
      _b('old-add', added: DateTime(2026, 1, 1)),
      _b('read1', last: DateTime(2026, 11, 1)),
      _b('done', last: DateTime(2026, 11, 9), done: DateTime(2026, 11, 9)),
      _b('new-add', added: DateTime(2026, 10, 1)),
      _b('read5', last: DateTime(2026, 11, 5)),
    ]);
    expect(r.map((b) => b.isbn), ['read5', 'read1', 'new-add', 'old-add']);
  });

  test('fromRow는 모든 시각을 현지 시각으로 읽는다', () {
    final b = MyBook.fromRow({
      'isbn': 'A',
      'created_at': '2026-11-17T10:00:00Z',
      'finished_at': '2026-11-17T11:00:00Z',
      'books': {'title': 'T'},
    });
    expect(b.addedAt.isUtc, isFalse);
    expect(b.finishedAt!.isUtc, isFalse);
  });
}
