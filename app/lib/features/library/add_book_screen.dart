import 'package:material_ui/material_ui.dart';

import '../../core/widgets/book_cover.dart';
import '../../core/widgets/yes24_credit.dart';
import '../sound/sound_types.dart';
import 'book_repository.dart';
import 'book_repository.dart' as repo;
import 'manual_book_screen.dart';
import 'scan_screen.dart';

/// 도서 API가 장르를 주지 않으므로 항상 사용자가 고른다. 장르 변경도 같은 창을 쓴다.
Future<Genre?> askGenre(
  BuildContext context, {
  String title = '어떤 분위기의 책인가요?',
  Genre? current,
}) => showModalBottomSheet<Genre>(
  context: context,
  isScrollControlled: true,
  barrierLabel: '닫기', // 기본 번역은 '스크림'으로 읽힌다
  builder: (context) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        for (final g in Genre.values)
          ListTile(
            leading: Icon(g.icon),
            title: Text(g.label),
            // selected가 스크린리더에 선택 상태로 전달된다
            selected: g == current,
            trailing: g == current ? const Icon(Icons.check) : null,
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
    this.owned = repo.isOwned,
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
  final Future<bool> Function(String isbn) owned;

  @override
  State<AddBookScreen> createState() => _AddBookScreenState();
}

class _AddBookScreenState extends State<AddBookScreen> {
  List<BookHit> _hits = const [];
  bool _busy = false;
  String? _lastQuery; // 마지막으로 끝난 검색어. 검색을 한 번이라도 했는지
  bool _failed = false;
  int _seq = 0; // 늦게 온 이전 검색 응답을 버린다

  void _fail() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('불러오지 못했습니다. 잠시 후 다시 시도해 주세요.')),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      _fail();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _search(String raw) async {
    final q = raw.trim();
    if (q.isEmpty) return;
    final seq = ++_seq;
    // 이전 결과가 새 검색어의 결과처럼 보이지 않게 먼저 비운다
    setState(() {
      _busy = true;
      _hits = const [];
      _lastQuery = null;
    });
    List<BookHit>? hits;
    try {
      hits = await widget.search(q);
    } catch (_) {
      if (seq == _seq) _fail();
    }
    if (!mounted || seq != _seq) return;
    setState(() {
      _busy = false;
      _hits = hits ?? const [];
      _failed = hits == null;
      _lastQuery = q;
    });
  }

  Future<void> _pick(BookHit hit) async {
    var owned = false;
    var ok = false;
    await _run(() async {
      owned = await widget.owned(hit.isbn);
      ok = true;
    });
    if (!ok || !mounted) return;
    if (owned) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('이미 서재에 있는 책이에요'),
          content: const Text('장르는 책 화면의 메뉴에서 바꿀 수 있어요.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('확인'),
            ),
          ],
        ),
      );
      return;
    }
    final genre = await askGenre(context);
    if (genre == null || !mounted) return; // 시트를 닫으면 등록하지 않는다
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
      // 가로 모드에서 키보드가 올라와도 넘치지 않게 화면 전체를 한 목록으로 스크롤한다.
      // ListView가 아래 안전 영역만큼 띄우므로 출처 표기가 제스처 막대와 겹치지 않는다.
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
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
            for (final h in _hits)
              ListTile(
                leading: BookCover(
                  url: h.coverUrl.isEmpty ? null : h.coverUrl,
                  width: 40,
                ),
                title: Text(h.title),
                subtitle: Text(h.author),
                enabled: !_busy,
                onTap: () => _pick(h),
              ),
            if (_lastQuery != null && _hits.isEmpty && !_failed)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '"$_lastQuery"에 맞는 책이 없어요',
                  textAlign: TextAlign.center,
                ),
              ),
            if (_lastQuery != null)
              TextButton(
                onPressed: () => _manual(_lastQuery),
                child: const Text('찾는 책이 없나요? 직접 입력'),
              ),
            const Padding(padding: EdgeInsets.all(8), child: Yes24Credit()),
          ],
        ),
      ),
    );
  }
}
