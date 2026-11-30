import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/widgets/book_cover.dart';
import '../../core/widgets/yes24_credit.dart';
import '../../main.dart';
import '../library/book_repository.dart';
import '../session/session_repository.dart';
import '../sound/sound_types.dart';
import '../session/now_playing_bar.dart';
import '../session/open_session.dart';
import 'home_data.dart';
import 'sararak_logo.dart';

typedef _Loaded = ({List<MyBook> books, Map<DateTime, Duration> read});

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.loadBooks, this.loadSessions, this.now});

  final Future<List<MyBook>> Function()? loadBooks;
  final Future<List<PastSession>> Function(DateTime from)? loadSessions;
  final DateTime Function()? now;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<_Loaded>? _data;

  DateTime _now() => (widget.now ?? DateTime.now)();

  Future<_Loaded> _load() async {
    final from = grassMonths(_now()).first.month;
    final (books, sessions) = await (
      (widget.loadBooks ?? myBooks)(),
      (widget.loadSessions ??
          (f) => const SessionRepository().endedSessions(from: f))(from),
    ).wait;
    return (books: sortReading(books), read: dailyRead(sessions));
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _data = _load()..ignore(); // 빌드 전에 실패해도 FutureBuilder가 오류를 받는다
    });
  }

  // 세션은 go('/session/end')로 떠나 push가 끝나지 않는다. 홈이 다시 만들어지며 initState가 읽는다.
  Future<void> _push(String path) async {
    await context.push(path);
    _reload();
  }

  Future<void> _openSession(String isbn) async {
    await openSession(context, isbn);
    _reload();
  }

  // 앱으로 돌아오면 다시 읽는다(자정을 넘겼으면 날짜와 잔디도 바뀐다)
  late final _life = AppLifecycleListener(onResume: _reload);

  @override
  void initState() {
    super.initState();
    _data = _load()..ignore();
    _life;
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = _now();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      bottomNavigationBar: const NowPlayingBar(),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
              child: Row(
                children: [
                  const SararakLogo(),
                  const Spacer(),
                  IconButton(
                    tooltip: '출처',
                    icon: const Icon(Icons.info_outline),
                    onPressed: () => context.push('/credits'),
                  ),
                  IconButton(
                    tooltip: '로그아웃',
                    icon: const Icon(Icons.logout),
                    onPressed: () => supabase.auth.signOut(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder(
                future: _data,
                builder: (context, snap) {
                  if (snap.hasError &&
                      snap.connectionState != ConnectionState.waiting) {
                    return Center(
                      child: TextButton(
                        onPressed: _reload,
                        child: const Text('다시 불러오기'),
                      ),
                    );
                  }
                  final d = snap.hasError ? null : snap.data;
                  if (d == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final others = d.books.skip(1).toList();
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    children: [
                      _Grass(today: now, read: d.read),
                      const SizedBox(height: 24),
                      // 큰 글꼴에서는 날짜가 제목을 쪼개지 않고 아랫줄로 내려간다
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.end,
                        spacing: 8,
                        children: [
                          Text('이어서 읽을까요?', style: text.headlineSmall),
                          Text(
                            '${formatMonthDay(now)} ${dayPartOf(now).label}',
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      d.books.isEmpty
                          ? _AddCard(onTap: () => _push('/add'))
                          : _ContinueCard(
                              book: d.books.first,
                              onStart: () => _openSession(d.books.first.isbn),
                            ),
                      if (others.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text('읽는 중인 다른 책', style: text.titleMedium),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 64 * 1.5 + 12,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final b in others)
                                Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: Tooltip(
                                    message: b.title,
                                    child: InkWell(
                                      onTap: () => _openSession(b.isbn),
                                      child: BookCover(
                                        url: b.coverUrl,
                                        width: 64,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 32),
                      const Yes24Credit(),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddCard extends StatelessWidget {
  const _AddCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      child: const Padding(
        padding: EdgeInsets.all(32),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [Icon(Icons.add), SizedBox(width: 8), Text('책 추가하기')],
        ),
      ),
    ),
  );
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.book, required this.onStart});

  final MyBook book;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final value = progressValue(book);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(url: book.coverUrl, width: 72),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    style: text.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (book.author != null) Text(book.author!),
                  const SizedBox(height: 8),
                  Text(progressLabel(book), style: text.bodySmall),
                  if (value != null) ...[
                    const SizedBox(height: 4),
                    LinearProgressIndicator(value: value),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(onPressed: onStart, child: const Text('읽기 시작')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 최근 3개월을 한 달 한 줄로(위가 오래된 달). 왼쪽에 월 이름, 위에 요일 머리줄.
class _Grass extends StatelessWidget {
  const _Grass({required this.today, required this.read});

  final DateTime today;
  final Map<DateTime, Duration> read;

  static const _cols = 37; // 앞 빈칸 최대 6 + 31일

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final months = grassMonths(today);
    final end = DateTime(today.year, today.month, today.day);
    const alpha = [0.0, 0.3, 0.6, 1.0];
    var readDays = 0;
    for (final m in months) {
      for (var d = 1; d <= m.days; d++) {
        final day = DateTime(m.month.year, m.month.month, d);
        if (!day.isAfter(end) && grassLevel(read[day] ?? Duration.zero) > 0) {
          readDays++;
        }
      }
    }
    return Semantics(
      label: '최근 3개월 독서 기록, 읽은 날 $readDays일',
      child: ExcludeSemantics(
        // 라벨은 칸 크기에 맞춘 보조 표시라 너무 커지지 않게 묶는다. 내용은 Semantics 라벨이 전한다.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: LayoutBuilder(
            builder: (context, box) {
              final style = Theme.of(context).textTheme.labelSmall!
                  .copyWith(color: c.onSurfaceVariant, height: 1);
              final scaled = MediaQuery.textScalerOf(context)
                  .scale(style.fontSize!);
              final gutter = scaled * 2.4 + 6; // '10월' 너비
              final slot = (box.maxWidth - gutter) / _cols;
              final gap = (slot * 0.15).clamp(1.0, 3.0);
              // 칸이 좁아 글자가 겹치면 일요일 열에만 표시한다.
              final allDays = slot >= 12 && slot >= scaled;
              Widget label(String s) => Text(s, style: style, softWrap: false);
              Widget row(
                double height,
                Widget? head,
                Widget? Function(int) at,
              ) => Row(
                children: [
                  SizedBox(
                    width: gutter,
                    height: height,
                    child: Align(alignment: Alignment.centerLeft, child: head),
                  ),
                  for (var col = 0; col < _cols; col++)
                    Expanded(
                      child: SizedBox(
                        height: height,
                        child: Center(child: at(col)),
                      ),
                    ),
                ],
              );
              return Column(
                key: const ValueKey('grass'),
                children: [
                  row(scaled, null, (col) {
                    if (!allDays && col % 7 != 0) return null;
                    return OverflowBox(
                      maxWidth: double.infinity,
                      child: label('일월화수목금토'[col % 7]),
                    );
                  }),
                  for (final (r, m) in months.indexed)
                    Padding(
                      padding: EdgeInsets.only(top: gap),
                      child: row(
                        slot > scaled ? slot : scaled,
                        label('${m.month.month}월'),
                        (col) {
                          final d = col - m.offset + 1;
                          if (d < 1 || d > m.days) return null;
                          final day = DateTime(m.month.year, m.month.month, d);
                          if (day.isAfter(end)) return null;
                          final l = grassLevel(read[day] ?? Duration.zero);
                          return Container(
                            key: ValueKey('grass-$r-$d'),
                            width: slot - gap,
                            height: slot - gap,
                            decoration: BoxDecoration(
                              color: l == 0
                                  ? c.surfaceContainerHighest
                                  : c.primary.withValues(alpha: alpha[l]),
                              border: day == end
                                  ? Border.all(color: c.onSurface, width: 1.5)
                                  : null,
                              borderRadius: BorderRadius.circular(slot / 6),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
