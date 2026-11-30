import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/book_cover.dart';
import '../../core/widgets/yes24_credit.dart';
import 'book_repository.dart';
import 'library_data.dart';

/// 전체 페이지를 모르면 null, 알면 0~1로 자른 진행률
double? progressValue(MyBook b) =>
    b.pages == null ? null : (b.currentPage / b.pages!).clamp(0.0, 1.0);

/// 조회 실패 때 가운데 버튼. 서재와 책 상세가 함께 쓴다.
class ReloadButton extends StatelessWidget {
  const ReloadButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: FilledButton(onPressed: onPressed, child: const Text('다시 불러오기')),
  );
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.loadBooks = myBooks});

  final Future<List<MyBook>> Function() loadBooks;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late Future<List<MyBook>> _books = widget.loadBooks();

  void _reload() => setState(() {
    _books = widget.loadBooks();
  });

  GoRouter? _router;
  bool _here = true;

  // go()로 돌아오면 push의 future가 끝나지 않으므로 위치 변화로 다시 읽는다.
  void _onRoute() {
    final here = _router!.routeInformationProvider.value.uri.path == '/library';
    if (here && !_here && mounted) _reload();
    _here = here;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = GoRouter.maybeOf(context);
    if (r == _router) return;
    _router?.routerDelegate.removeListener(_onRoute);
    _router = r?..routerDelegate.addListener(_onRoute);
    _here = true;
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_onRoute);
    super.dispose();
  }

  void _push(String path) => context.push(path);

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('서재'),
        // 탭 막대는 높이가 고정이라 글자 배율을 1.5배까지만 키운다
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: const TabBar(
              enableFeedback: false,
              tabs: [
                Tab(text: '읽는 중'),
                Tab(text: '완독'),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _push('/add'),
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder(
        future: _books,
        builder: (context, snap) {
          if (snap.hasError) return ReloadButton(onPressed: _reload);
          final books = snap.data;
          if (books == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return TabBarView(
            children: [
              _Grid(
                books: sortReading(books),
                empty: '책을 추가해 보세요',
                progress: true,
                onOpen: (b) => _push('/book/${b.isbn}'),
              ),
              _Grid(
                books: sortFinished(books),
                empty: '아직 다 읽은 책이 없어요',
                progress: false,
                onOpen: (b) => _push('/book/${b.isbn}'),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.books,
    required this.empty,
    required this.progress,
    required this.onOpen,
  });

  final List<MyBook> books;
  final String empty;
  final bool progress;
  final void Function(MyBook) onOpen;

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    return CustomScrollView(
      slivers: [
        if (books.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text(empty)),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) => SliverGrid.builder(
                // 칸 높이 = 표지(2:3) + 진행 바 + 글자 두 줄. 글꼴 배율이 커져도 넘치지 않게 계산한다.
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 16,
                  mainAxisExtent:
                      (constraints.crossAxisExtent - 24) / 3 * 1.5 +
                      8 + // 진행 바 6 + 반올림 여유 2
                      2 * _lineHeight(context, small),
                ),
                itemCount: books.length,
                itemBuilder: (context, i) {
                  final b = books[i];
                  final p = progress ? progressValue(b) : null;
                  return InkWell(
                    onTap: () => onOpen(b),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 글자가 계산보다 높으면 표지가 조금 줄어 넘치지 않는다
                        Expanded(
                          child: LayoutBuilder(
                            builder: (_, c) => Align(
                              alignment: Alignment.topLeft,
                              child: BookCover(
                                url: b.coverUrl,
                                width: c.maxWidth < c.maxHeight / 1.5
                                    ? c.maxWidth
                                    : c.maxHeight / 1.5,
                              ),
                            ),
                          ),
                        ),
                        if (p != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: LinearProgressIndicator(
                              value: p,
                              minHeight: 2,
                            ),
                          ),
                        Text(
                          b.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: small,
                        ),
                        Text(
                          b.author ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: small,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        const SliverToBoxAdapter(
          child: Padding(padding: EdgeInsets.all(16), child: Yes24Credit()),
        ),
      ],
    );
  }
}

/// 글자 한 줄의 실제 높이(배율 반영). 글꼴 크기 x 줄 간격 어림은 큰 배율에서 모자란다.
double _lineHeight(BuildContext context, TextStyle? style) => (TextPainter(
  text: TextSpan(text: '가', style: style),
  textScaler: MediaQuery.textScalerOf(context),
  textDirection: TextDirection.ltr,
)..layout()).height;
