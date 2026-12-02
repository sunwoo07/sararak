import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../main.dart';
import '../sound/sound_types.dart';
import 'book_repository.dart';

/// finish가 user_books에 쓰는 본문. 전체 페이지를 알면 현재 페이지도 끝으로 맞춘다.
Map<String, dynamic> finishUpdate(MyBook b, DateTime now) => {
  'finished_at': now.toUtc().toIso8601String(),
  if (b.pages != null) 'current_page': b.pages,
};

/// 공백뿐인 감상은 저장하지 않는다.
String? cleanReview(String? text) {
  final t = text?.trim();
  return t == null || t.isEmpty ? null : t;
}

/// 서재 책을 바꾸는 동작. RLS가 현재 사용자 행으로 좁힌다.
class BookActions {
  const BookActions();

  Future<void> setGenre(String isbn, Genre g) =>
      supabase.from('user_books').update({'genre': g.key}).eq('isbn', isbn);

  /// 세션은 외래 키로 함께 지워진다. books 행은 직접 입력한 책만 트리거가 지우고 공용 책은 남는다.
  Future<void> delete(String isbn) =>
      supabase.from('user_books').delete().eq('isbn', isbn);

  Future<void> finish(MyBook b) => supabase
      .from('user_books')
      .update(finishUpdate(b, DateTime.now()))
      .eq('isbn', b.isbn);

  Future<void> saveReview(String isbn, {int? rating, String? review}) =>
      supabase
          .from('user_books')
          .update({'rating': rating, 'review': cleanReview(review)})
          .eq('isbn', isbn);

  Future<int> sessionCount(String isbn) =>
      supabase.from('reading_sessions').count().eq('isbn', isbn);
}

final bookActionsProvider = Provider((ref) => const BookActions());
