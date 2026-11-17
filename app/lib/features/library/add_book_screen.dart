import 'package:material_ui/material_ui.dart';

import '../sound/sound_types.dart';
import 'book_repository.dart';
import 'book_repository.dart' as repo;
import 'manual_book_screen.dart';
import 'scan_screen.dart';

/// 도서 API가 장르를 주지 않으므로 항상 사용자가 고른다
Future<Genre?> askGenre(BuildContext context) => showModalBottomSheet<Genre>(
  context: context,
  isScrollControlled: true,
  builder: (context) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            '어떤 분위기의 책인가요?',
            style: Theme.of(context).textTheme.titleMedium,
          ),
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

Future<String?> _scan(BuildContext context) =>
    Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const ScanScreen()));

class AddBookScreen extends StatefulWidget {
  const AddBookScreen({
    super.key,
    this.search = repo.searchBooks,
    this.add = repo.addBook,
    this.addManual = repo.addManualBook,
    this.scan = _scan,
    this.lookup = repo.lookupIsbn,
  });

  final Future<List<BookHit>> Function(String q) search;
  final Future<void> Function(String isbn, {required Genre genre}) add;
  final Future<void> Function({
    required String title,
    String? author,
    int? pages,
    required Genre genre,
  })
  addManual;
  final Future<String?> Function(BuildContext) scan;
  final Future<BookHit?> Function(String isbn) lookup;

  @override
  State<AddBookScreen> createState() => _AddBookScreenState();
}

class _AddBookScreenState extends State<AddBookScreen> {
  List<BookHit> _hits = const [];
  bool _busy = false;
  String? _lastQuery; // 검색을 한 번이라도 했는지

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
      if (mounted) {
        setState(() {
          _hits = hits;
          _lastQuery = q.trim();
        });
      }
    });
  }

  Future<void> _pick(BookHit hit) async {
    final genre = await askGenre(context);
    if (genre == null) return; // 시트를 닫으면 등록하지 않는다
    await _run(() async {
      await widget.add(hit.isbn, genre: genre);
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  void _manual(String? title) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ManualBookScreen(initialTitle: title, add: widget.addManual),
    ),
  );

  Future<void> _scanIsbn() async {
    final isbn = await widget.scan(context);
    if (isbn == null || !mounted) return;
    BookHit? hit;
    var ok = false;
    await _run(() async {
      hit = await widget.lookup(isbn);
      ok = true;
    });
    if (!ok || !mounted) return;
    if (hit != null) return _pick(hit!);
    final manual = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('YES24에 없는 책이에요'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('닫기'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('직접 입력'),
          ),
        ],
      ),
    );
    if (manual == true && mounted) _manual(null);
  }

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
              decoration: InputDecoration(
                hintText: '제목이나 저자로 검색',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  tooltip: '바코드로 찾기',
                  onPressed: _busy ? null : _scanIsbn,
                ),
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
                if (_lastQuery != null)
                  TextButton(
                    onPressed: () => _manual(_lastQuery),
                    child: const Text('찾는 책이 없나요? 직접 입력'),
                  ),
              ],
            ),
          ),
          // YES24 Open API 이용 조건: 출처 표기
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              '도서 정보 제공: 예스24',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}
