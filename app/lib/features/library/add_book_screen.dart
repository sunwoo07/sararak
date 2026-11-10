import 'package:flutter/material.dart';

import '../sound/sound_types.dart';
import 'book_repository.dart';
import 'book_repository.dart' as repo;

class AddBookScreen extends StatefulWidget {
  const AddBookScreen({
    super.key,
    this.search = repo.searchBooks,
    this.lookupGenre = repo.lookupGenre,
    this.add = repo.addBook,
  });

  final Future<List<BookHit>> Function(String q) search;
  final Future<Genre?> Function(String isbn) lookupGenre;
  final Future<void> Function(String isbn, {Genre? genre}) add;

  @override
  State<AddBookScreen> createState() => _AddBookScreenState();
}

class _AddBookScreenState extends State<AddBookScreen> {
  List<BookHit> _hits = const [];
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('불러오지 못했습니다. 잠시 후 다시 시도해 주세요.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _search(String q) {
    if (q.trim().isEmpty) return;
    _run(() async {
      final hits = await widget.search(q.trim());
      if (mounted) setState(() => _hits = hits);
    });
  }

  Future<void> _pick(BookHit hit) async {
    Genre? genre;
    var looked = false;
    await _run(() async {
      genre = await widget.lookupGenre(hit.isbn);
      looked = true;
    });
    if (!looked || !mounted) return;
    final known = genre != null;
    // 시트가 떠 있는 동안에는 로딩 표시를 하지 않는다
    if (!known) genre = await _askGenre();
    if (genre == null) return; // 시트를 닫으면 등록하지 않는다
    await _run(() async {
      await (known ? widget.add(hit.isbn) : widget.add(hit.isbn, genre: genre));
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  Future<Genre?> _askGenre() => showModalBottomSheet<Genre>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('어떤 분위기의 책인가요?', style: TextStyle(fontSize: 16)),
          ),
          for (final g in Genre.values)
            ListTile(
              leading: Icon(g.icon),
              title: Text(g.label),
              onTap: () => Navigator.of(context).pop(g),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('책 추가')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: '제목이나 저자로 검색',
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: _search,
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              children: [
                for (final h in _hits)
                  ListTile(
                    leading: h.coverUrl.isEmpty
                        ? const Icon(Icons.menu_book)
                        : Image.network(h.coverUrl, width: 40),
                    title: Text(h.title),
                    subtitle: Text(h.author),
                    enabled: !_busy,
                    onTap: () => _pick(h),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
