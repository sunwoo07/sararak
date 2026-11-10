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
    this.author,
    this.coverUrl,
    this.pages,
    this.genre,
    this.currentPage = 0,
    this.finishedAt,
  });

  final String isbn, title;
  final String? author, coverUrl;
  final int? pages;
  final Genre? genre;
  final int currentPage;
  final DateTime? finishedAt;

  /// user_books 행 + books(...) 조인
  factory MyBook.fromRow(Map<String, dynamic> r) {
    final b = r['books'] as Map<String, dynamic>;
    final finished = r['finished_at'] as String?;
    return MyBook(
      isbn: r['isbn'] as String,
      title: b['title'] as String,
      author: b['author'] as String?,
      coverUrl: b['cover_url'] as String?,
      pages: b['pages'] as int?,
      genre: Genre.fromKey((r['genre'] ?? b['genre']) as String?),
      currentPage: r['current_page'] as int? ?? 0,
      finishedAt: finished == null ? null : DateTime.parse(finished),
    );
  }
}

const myBookColumns =
    'isbn, genre, current_page, finished_at, books(title, author, cover_url, pages, genre)';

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

/// book 함수가 알라딘에서 받아 books에 저장하고 판별한 장르를 돌려준다
Future<Genre?> lookupGenre(String isbn) async {
  final res = await supabase.functions.invoke('book', body: {'isbn': isbn});
  return Genre.fromKey(res.data['genre'] as String?);
}

/// lookupGenre가 books 행을 이미 만들었다. 이미 서재에 있으면 그대로 둔다.
Future<void> addBook(String isbn, {Genre? genre}) => supabase
    .from('user_books')
    .upsert({'isbn': isbn, 'genre': genre?.key}, ignoreDuplicates: true);

Future<List<MyBook>> myReadingBooks() async {
  final rows = await supabase
      .from('user_books')
      .select(myBookColumns)
      .isFilter('finished_at', null)
      .order('created_at', ascending: false);
  return rows.map(MyBook.fromRow).toList();
}

Future<MyBook?> myBook(String isbn) async {
  final row = await supabase
      .from('user_books')
      .select(myBookColumns)
      .eq('isbn', isbn)
      .maybeSingle();
  return row == null ? null : MyBook.fromRow(row);
}
