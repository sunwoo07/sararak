import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/reload_on_return.dart';
import '../../core/widgets/reason_icons.dart';
import '../../core/widgets/yes24_credit.dart';
import '../../core/widgets/reload_button.dart';
import '../library/book_repository.dart';
import '../session/session_controller.dart';
import '../session/session_repository.dart';
import 'records_data.dart';
import 'session_card.dart';

class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key, this.loadSessions, this.loadBooks, this.now});

  final Future<List<PastSession>> Function(DateTime from, DateTime to)?
  loadSessions;
  final Future<List<MyBook>> Function()? loadBooks;
  final DateTime Function()? now;

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen>
    with ReloadOnReturn {
  late DateTime _today = _clock();
  late DateTime _month = DateTime(_today.year, _today.month);
  DateTime? _selected;
  late Future<({List<PastSession> sessions, Map<String, MyBook> books})> _data =
      _load();
  Map<String, MyBook>? _books;

  DateTime _clock() => (widget.now ?? DateTime.now)();

  // 앱으로 돌아올 때 날짜가 바뀌었으면 오늘로 옮기고, 아니면 기록만 새로 읽는다
  late final _life = AppLifecycleListener(onResume: _onResume);

  @override
  void initState() {
    super.initState();
    _selected = DateTime(_today.year, _today.month, _today.day);
    _life;
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  // 다른 탭에서 책을 지우거나 세션을 끝냈으면 반영한다
  @override
  String get returnPath => '/records';

  @override
  void onReturn() => _onResume();

  void _onResume() {
    // 다른 탭에서 장르나 제목을 바꿨을 수 있어 책도 다시 읽는다
    _books = null;
    final now = _clock();
    if (DateUtils.isSameDay(now, _today)) return _reload();
    setState(() {
      _today = now;
      _month = DateTime(now.year, now.month);
      _selected = DateTime(now.year, now.month, now.day);
      _data = _load();
    });
  }

  Future<({List<PastSession> sessions, Map<String, MyBook> books})>
  _load() async {
    final from = _month;
    final to = DateTime(from.year, from.month + 1);
    final sessions =
        await (widget.loadSessions ??
            (f, t) => ref
                .read(sessionRepositoryProvider)
                .endedSessions(from: f, to: t))(from, to);
    // 책은 캐시해 두고, 탭이 살아 있는 사이 새 책의 세션이 오면 다시 읽는다
    if (_books == null || sessions.any((s) => !_books!.containsKey(s.isbn))) {
      _books = {
        for (final b in await (widget.loadBooks ?? myBooks)()) b.isbn: b,
      };
    }
    return (sessions: sessions, books: _books!);
  }

  void _go(int delta) {
    _today = _clock();
    final next = DateTime(_month.year, _month.month + delta);
    if (delta > 0 && !canGoNext(_month, _today)) return;
    final thisMonth = DateTime(_today.year, _today.month);
    setState(() {
      _month = next;
      // 이번 달로 돌아오면 오늘을, 지난 달은 고를 때까지 안내를 보인다
      _selected = next == thisMonth
          ? DateTime(_today.year, _today.month, _today.day)
          : null;
      _data = _load();
    });
  }

  void _reload() => setState(() {
    _data = _load();
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v != 0) _go(v < 0 ? 1 : -1);
          },
          child: FutureBuilder(
            future: _data,
            builder: (context, snap) {
              // FutureBuilder는 새 future를 기다리는 동안 이전 data/error를 들고 있다
              final done = snap.connectionState == ConnectionState.done;
              final data = done ? snap.data : null;
              final Widget body;
              if (done && snap.hasError) {
                body = ReloadButton(onPressed: _reload);
              } else if (data == null) {
                body = const Center(child: CircularProgressIndicator());
              } else {
                body = _content(data.sessions, data.books, scheme);
              }
              return Column(
                children: [
                  _header(),
                  Expanded(child: body),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Yes24Credit(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        tooltip: '이전 달',
        icon: const Icon(Icons.chevron_left),
        onPressed: () => _go(-1),
      ),
      Text(
        '${_month.year}년 ${_month.month}월',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      IconButton(
        tooltip: '다음 달',
        icon: const Icon(Icons.chevron_right),
        onPressed: canGoNext(_month, _today) ? () => _go(1) : null,
      ),
    ],
  );

  Widget _content(
    List<PastSession> sessions,
    Map<String, MyBook> books,
    ColorScheme scheme,
  ) {
    final marks = dayMarks(sessions);
    final cells = monthCells(_month);
    final sel = _selected;
    final list = sel == null
        ? const <PastSession>[]
        : sessionsOn(sessions, sel);
    final todayKey = DateTime(_today.year, _today.month, _today.day);
    return ListView(
      children: [
        Row(
          children: [
            for (final w in const ['일', '월', '화', '수', '목', '금', '토'])
              Expanded(child: Center(child: Text(w))),
          ],
        ),
        for (var r = 0; r < cells.length; r += 7)
          Row(
            children: [
              for (final day in cells.sublist(r, r + 7))
                Expanded(
                  child: day == null
                      ? const SizedBox(height: 52)
                      : _cell(
                          day,
                          marks[day],
                          day == sel,
                          day == todayKey,
                          day.isAfter(todayKey),
                          scheme,
                        ),
                ),
            ],
          ),
        const Divider(),
        if (sel == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('날짜를 눌러 그날의 기록을 보세요')),
          ),
        if (sel != null && list.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('이날은 읽은 기록이 없어요')),
          ),
        for (final s in list) SessionCard(session: s, book: books[s.isbn]),
      ],
    );
  }

  Widget _cell(
    DateTime day,
    ReadDay? mark,
    bool selected,
    bool isToday,
    bool future,
    ColorScheme scheme,
  ) {
    return InkWell(
      // 아직 오지 않은 날은 고를 수 없다
      onTap: future ? null : () => setState(() => _selected = day),
      child: SizedBox(
        height: 52,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? scheme.primaryContainer : null,
              ),
              // 칸 크기가 고정이라 큰 글꼴에서는 칸에 맞게 줄인다
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                    color: future ? scheme.outline : null,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 16,
              child: mark == null
                  ? null
                  : mark.weather == null
                  ? Center(
                      child: Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : Icon(weatherIcon(mark.weather!, mark.dayPart), size: 16),
            ),
          ],
        ),
      ),
    );
  }
}
