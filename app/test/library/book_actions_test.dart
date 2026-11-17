import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/book_actions.dart';
import 'package:sararak/features/library/book_repository.dart';

MyBook book({int? pages}) =>
    MyBook(isbn: 'A', title: 'T', pages: pages, addedAt: DateTime(2026));

void main() {
  test('finishUpdate: 전체 페이지를 알면 현재 페이지도 맞춘다', () {
    final now = DateTime.utc(2026, 11, 17);
    expect(finishUpdate(book(pages: 320), now), {
      'finished_at': now.toIso8601String(),
      'current_page': 320,
    });
    expect(finishUpdate(book(), now), {'finished_at': now.toIso8601String()});
  });

  test('cleanReview', () {
    expect(cleanReview('  '), isNull);
    expect(cleanReview(null), isNull);
    expect(cleanReview(' 좋았다 '), '좋았다');
  });

  test('withLastReadAt은 link, rating, review를 유지한다', () {
    final b = MyBook(
      isbn: 'A',
      title: 'T',
      addedAt: DateTime(2026),
      link: 'u',
      rating: 4,
      review: 'r',
    ).withLastReadAt(DateTime(2026, 2));
    expect((b.link, b.rating, b.review), ('u', 4, 'r'));
  });
}
