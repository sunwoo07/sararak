import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import '../../main.dart';
import '../sound/sound_types.dart';

class BookHit {
  const BookHit({
    required this.isbn,
    required this.title,
    required this.author,
    required this.coverUrl,
  });

  final String isbn, title, author, coverUrl;
}

class MyBook {
  const MyBook({
    required this.isbn,
    required this.title,
    required this.addedAt,
    this.author,
    this.coverUrl,
    this.pages,
    this.genre,
    this.currentPage = 0,
    this.finishedAt,
    this.lastReadAt,
    this.link,
    this.rating,
    this.review,
  });

  final String isbn, title;
  final String? author, coverUrl, link, review;
  final int? rating;
  final int? pages;
  final Genre? genre;
  final int currentPage;
  final DateTime? finishedAt;
  final DateTime addedAt;

  /// 끝난 세션 중 가장 늦은 ended_at
  final DateTime? lastReadAt;

  MyBook withLastReadAt(DateTime? t) => MyBook(
    isbn: isbn,
    title: title,
    addedAt: addedAt,
    author: author,
    coverUrl: coverUrl,
    pages: pages,
    genre: genre,
    currentPage: currentPage,
    finishedAt: finishedAt,
    lastReadAt: t,
    link: link,
    rating: rating,
    review: review,
  );

  /// user_books 행 + books(...) 조인
  factory MyBook.fromRow(Map<String, dynamic> r) {
    final b = r['books'] as Map<String, dynamic>;
    final finished = r['finished_at'] as String?;
    return MyBook(
      isbn: r['isbn'] as String,
      title: b['title'] as String,
      addedAt: DateTime.parse(r['created_at'] as String).toLocal(),
      author: b['author'] as String?,
      coverUrl: b['cover_url'] as String?,
      pages: b['pages'] as int?,
      genre: Genre.fromKey((r['genre'] ?? b['genre']) as String?),
      currentPage: r['current_page'] as int? ?? 0,
      finishedAt: finished == null ? null : DateTime.parse(finished).toLocal(),
      link: b['link'] as String?,
      rating: r['rating'] as int?,
      review: r['review'] as String?,
    );
  }
}

const myBookColumns =
    'isbn, genre, current_page, finished_at, created_at, rating, review, books(title, author, cover_url, pages, genre, link)';

Future<List<BookHit>> searchBooks(String q) async {
  final res = await supabase.functions.invoke('book', body: {'q': q});
  return [
    for (final it in (res.data['items'] as List))
      BookHit(
        isbn: it['isbn'],
        title: it['title'],
        author: it['author'],
        coverUrl: it['cover_url'],
      ),
  ];
}

/// book 함수가 YES24에서 받아 books에 저장한 뒤, 사용자가 고른 장르로 서재에 넣는다.
/// 이미 서재에 있으면 그대로 둔다.
Future<void> addBook(String isbn, {required Genre genre}) async {
  // 바코드로 이미 조회했거나 다른 사용자가 넣은 책이면 YES24를 다시 부르지 않는다
  final known = await supabase
      .from('books')
      .select('isbn')
      .eq('isbn', isbn)
      .maybeSingle();
  if (known == null) {
    await supabase.functions.invoke('book', body: {'isbn': isbn});
  }
  await supabase.from('user_books').upsert({
    'isbn': isbn,
    'genre': genre.key,
  }, ignoreDuplicates: true);
}

/// 이미 내 서재에 있는 책인지
Future<bool> isOwned(String isbn) async =>
    await supabase
        .from('user_books')
        .select('isbn')
        .eq('isbn', isbn)
        .maybeSingle() !=
    null;

/// 읽는 중과 완독 전부. 정렬은 화면이 한다.
Future<List<MyBook>> myBooks() async {
  final (rows, sessions) = await (
    supabase.from('user_books').select(myBookColumns),
    supabase
        .from('reading_sessions')
        .select('isbn, ended_at')
        .not('ended_at', 'is', null)
        // 최대 1000행이라 넘치면 오래된 것부터 버리도록 순서를 정한다
        .order('ended_at', ascending: false),
  ).wait;
  return withLastRead(rows.map(MyBook.fromRow).toList(), [
    for (final s in sessions)
      (
        isbn: s['isbn'] as String,
        endedAt: DateTime.parse(s['ended_at'] as String).toLocal(),
      ),
  ]);
}

List<MyBook> withLastRead(
  List<MyBook> books,
  List<({String isbn, DateTime endedAt})> ended,
) {
  final last = <String, DateTime>{};
  for (final e in ended) {
    final cur = last[e.isbn];
    if (cur == null || e.endedAt.isAfter(cur)) last[e.isbn] = e.endedAt;
  }
  return [for (final b in books) b.withLastReadAt(last[b.isbn])];
}

/// 읽는 중인 책: 최근 읽은 순, 안 읽은 책은 그 뒤에 최근 추가 순
List<MyBook> sortReading(Iterable<MyBook> books) {
  final r = books.where((b) => b.finishedAt == null).toList();
  r.sort((a, b) {
    final x = a.lastReadAt, y = b.lastReadAt;
    if (x != null && y != null) return y.compareTo(x);
    if (x != null) return -1;
    if (y != null) return 1;
    return b.addedAt.compareTo(a.addedAt);
  });
  return r;
}

Future<MyBook?> myBook(String isbn) async {
  final row = await supabase
      .from('user_books')
      .select(myBookColumns)
      .eq('isbn', isbn)
      .maybeSingle();
  return row == null ? null : MyBook.fromRow(row);
}

/// YES24에 없는 책: book 함수가 books 행을 만들고, 그 isbn으로 서재에 넣는다.
Future<String> addManualBook({
  required String title,
  String? author,
  int? pages,
  required Genre genre,
}) async {
  // 함수가 책 행과 내 서재를 함께 만든다(한쪽만 남지 않게)
  final res = await supabase.functions.invoke(
    'book',
    body: {
      'manual': {'title': title, 'author': author, 'pages': pages},
      'genre': genre.key,
    },
  );
  return (res.data as Map)['isbn'] as String;
}

/// ISBN으로 한 권 조회. 없으면 null (이 호출이 books 행을 만든다)
Future<BookHit?> lookupIsbn(String isbn) async {
  try {
    final res = await supabase.functions.invoke('book', body: {'isbn': isbn});
    final row = res.data as Map;
    return BookHit(
      isbn: row['isbn'] as String,
      title: row['title'] as String,
      author: row['author'] as String? ?? '',
      coverUrl: row['cover_url'] as String? ?? '',
    );
  } on FunctionException catch (e) {
    if (e.status == 404) return null;
    rethrow;
  }
}
