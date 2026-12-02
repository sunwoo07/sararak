import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/book_cover.dart';
import '../../core/widgets/reload_button.dart';
import '../../core/widgets/yes24_credit.dart';
import 'book_repository.dart';
import 'library_data.dart';

/// 전체 페이지를 모르면 null, 알면 0~1로 자른 진행률
double? progressValue(MyBook b) =>
    b.pages == null ? null : (b.currentPage / b.pages!).clamp(0.0, 1.0);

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
        tooltip: '책 추가',
        onPressed: () => _push('/add'),
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder(
        future: _books,
        builder: (context, snap) {
          // 다시 불러오는 동안은 이전 오류 대신 스피너를 보인다
          if (snap.hasError && snap.connectionState == ConnectionState.done) {
            return ReloadButton(onPressed: _reload);
          }
          final books = snap.hasError ? null : snap.data;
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
    // 가로 모드에서 왼쪽 컷아웃 안으로 들어가지 않게 한다
    return SafeArea(
      top: false,
      bottom: false,
      child: CustomScrollView(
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
                builder: (context, constraints) {
                  final w = constraints.crossAxisExtent;
                  // 세로에서는 3열. 가로처럼 낮은 화면에서는 한 칸이 보이는 높이에 들어오도록 표지를 줄이고 열을 늘린다
                  final target = min(
                    150.0,
                    constraints.viewportMainAxisExtent * 0.4,
                  );
                  final wide = ((w + 12) / (target + 12)).floor();
                  final cols = wide > 3 ? wide : _minColumns(context, small);
                  return SliverGrid.builder(
                    // 칸 높이 = 표지(2:3) + 진행 바 + 글자 두 줄. 글꼴 배율이 커져도 넘치지 않게 계산한다.
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 16,
                      mainAxisExtent:
                          (w - 12 * (cols - 1)) / cols * 1.5 +
                          9 + // 진행 바 7 + 반올림 여유 2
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
                              // 칸 전체가 진행 막대로 읽히지 않게 막대 대신 글로 알린다
                              Semantics(
                                label: '${(p * 100).round()}% 읽음',
                                child: ExcludeSemantics(
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: LinearProgressIndicator(
                                      value: p,
                                      // 0%일 때도 트랙이 보이게
                                      backgroundColor: Theme.of(context)
                                          .colorScheme
                                          .outlineVariant,
                                    ),
                                  ),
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
                  );
                },
              ),
            ),
          const SliverToBoxAdapter(
            // 아래쪽은 마지막 줄을 책 추가 버튼 위로 올릴 수 있게 비운다
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 88),
              child: Yes24Credit(),
            ),
          ),
        ],
      ),
    );
  }
}

/// 세로 기본 열 수. 글꼴 배율이 크면 3열 칸에 제목이 두세 글자밖에 안 들어가 열을 줄인다.
int _minColumns(BuildContext context, TextStyle? style) {
  final size = style?.fontSize ?? 12;
  final ratio = MediaQuery.textScalerOf(context).scale(size) / size;
  return ratio >= 2.5 ? 1 : (ratio >= 1.6 ? 2 : 3);
}

/// 글자 한 줄의 실제 높이(배율 반영). 글꼴 크기 x 줄 간격 어림은 큰 배율에서 모자란다.
double _lineHeight(BuildContext context, TextStyle? style) => (TextPainter(
  text: TextSpan(text: '가', style: style),
  textScaler: MediaQuery.textScalerOf(context),
  textDirection: TextDirection.ltr,
)..layout()).height;
