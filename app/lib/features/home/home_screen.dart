import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/reload_on_return.dart';
import '../../core/widgets/book_cover.dart';
import '../../core/widgets/reload_button.dart';
import '../../core/widgets/yes24_credit.dart';
import '../../main.dart';
import '../../shell.dart';
import '../library/book_repository.dart';
import '../session/session_controller.dart';
import '../session/session_repository.dart';
import '../sound/location_weather.dart';
import '../sound/sound_types.dart';
import '../session/now_playing_bar.dart';
import '../session/open_session.dart';
import 'home_data.dart';
import 'sararak_logo.dart';

typedef _Loaded = ({List<MyBook> books, Map<DateTime, Duration> read});

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.loadBooks, this.loadSessions, this.now});

  final Future<List<MyBook>> Function()? loadBooks;
  final Future<List<PastSession>> Function(DateTime from)? loadSessions;
  final DateTime Function()? now;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with ReloadOnReturn {
  Future<_Loaded>? _data;

  DateTime _now() => (widget.now ?? DateTime.now)();

  Future<_Loaded> _load() async {
    prefetchWeather().ignore();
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

  // 다시 읽기는 ReloadOnReturn이 맡는다: push에서 돌아오든 go로 돌아오든 위치가 '/'로 바뀐다
  void _push(String path) => context.push(path);

  void _openSession(MyBook b) => openSession(context, b.isbn, book: b);

  // 앱으로 돌아오면 다시 읽는다(자정을 넘겼으면 날짜와 잔디도 바뀐다)
  late final _life = AppLifecycleListener(onResume: _reload);

  @override
  String get returnPath => '/';

  @override
  void onReturn() => _reload();

  // 오프라인으로 시작해 실패했다면 열린 세션 복구도 다시 한다
  void _retry() {
    _reload();
    resumeOpenSession(context, ref);
  }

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

  Future<void> _logout() async {
    final session = ref.read(sessionControllerProvider);
    final ok =
        await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('로그아웃할까요?'),
            content: session == null
                ? null
                : const Text('읽던 세션은 멈춰 두고, 다시 로그인하면 이어서 읽을 수 있어요.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: const Text('취소'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('로그아웃'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    if (session != null) {
      final c = ref.read(sessionControllerProvider.notifier);
      // 로그아웃한 동안 시간이 흐르지 않게 멈춰 두고, 소리는 끈다
      if (!session.paused) await c.togglePause().catchError((_) {});
      await c.stop();
    }
    // 오프라인이면 서버 호출은 실패해도 기기의 세션은 지워져 로그아웃된다
    supabase.auth.signOut().ignore();
  }

  @override
  Widget build(BuildContext context) {
    final now = _now();
    final text = Theme.of(context).textTheme;
    final reading = ref.watch(sessionControllerProvider)?.book.isbn;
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
                    onPressed: _logout,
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
                    return ReloadButton(onPressed: _retry);
                  }
                  final d = snap.hasError ? null : snap.data;
                  if (d == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final books = readingFirst(d.books, reading);
                  final others = books.skip(1).toList();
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
                      books.isEmpty
                          ? _AddCard(onTap: () => _push('/add'))
                          : _ContinueCard(
                              book: books.first,
                              onStart: () => _openSession(books.first),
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
                                      onTap: () => _openSession(b),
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
                    // 진행은 위 글이 알린다. 카드가 진행 막대로 읽히지 않게 한다
                    ExcludeSemantics(
                      child: LinearProgressIndicator(value: value),
                    ),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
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
                              // 다크에서는 빈 칸이 바탕에 묻히지 않게 한 단계 밝은 선 색
                              color: l == 0
                                  ? (dark
                                        ? c.outlineVariant
                                        : c.surfaceContainerHighest)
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
