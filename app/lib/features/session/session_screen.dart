import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/book_cover.dart';
import '../../core/widgets/lp_disc.dart';
import '../../core/widgets/reason_icons.dart';
import '../../core/widgets/yes24_credit.dart';
import '../library/book_repository.dart';
import 'session_clock.dart';
import 'session_controller.dart';

/// 탭 없는 전체 화면. 나가려면 "읽기 끝내기".
class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({super.key, required this.isbn, this.book});

  final String isbn;
  final MyBook? book;

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  Timer? _tick;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    if (ref.read(sessionControllerProvider) == null) _begin();
  }

  Future<void> _begin() async {
    setState(() => _error = null);
    try {
      final book = widget.book ?? await myBook(widget.isbn);
      if (book == null) throw StateError('서재에 없는 책');
      final stale = await ref
          .read(sessionControllerProvider.notifier)
          .begin(book);
      // 오래 열린 세션이 남아 있었다: 그 세션을 먼저 끝내고 이 책을 시작한다
      if (stale != null && mounted) {
        context.go('/session/end', extra: stale.withNext(book.isbn));
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sessionControllerProvider);
    if (s == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : TextButton(
                  onPressed: _begin,
                  child: const Text('시작하지 못했습니다. 다시 시도'),
                ),
        ),
      );
    }

    final c = ref.read(sessionControllerProvider.notifier);
    final theme = Theme.of(context);
    final row = s.row;
    final elapsed = readTime(
      startedAt: row.startedAt,
      pausedMs: row.pausedMs,
      pausedAt: row.pausedAt,
      now: DateTime.now(),
    );
    final spinning = s.track != null && s.musicOn && !s.paused;

    // 뒤로 가기나 내리기는 세션을 끝내지 않는다. 홈 아래 미니 플레이어에서 돌아온다.
    return Scaffold(
      // 내리기 버튼은 겹쳐 띄워 세로 공간을 쓰지 않는다
      floatingActionButtonLocation: FloatingActionButtonLocation.startTop,
      floatingActionButton: IconButton(
        tooltip: '홈으로',
        icon: const Icon(Icons.keyboard_arrow_down),
        onPressed: () => context.canPop() ? context.pop() : context.go('/'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              const Spacer(),
              SizedBox(
                width: 180,
                height: 200,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    if (s.hasMusic)
                      Positioned(
                        right: -10,
                        bottom: -14,
                        child: LpDisc(
                          coverUrl: s.track?.coverUrl,
                          fallback: row.mood.color,
                          spinning: spinning,
                          size: 96,
                        ),
                      ),
                    BookCover(url: s.book.coverUrl),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Text(s.book.title, style: theme.textTheme.titleMedium),
              if (s.book.author != null)
                Text(s.book.author!, style: theme.textTheme.bodySmall),
              const Yes24Credit(),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _hms(elapsed),
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: s.paused ? theme.disabledColor : null,
                    ),
                  ),
                  IconButton(
                    key: const Key('pause-session'),
                    tooltip: s.paused ? '다시 읽기' : '잠깐 멈추기',
                    icon: Icon(s.paused ? Icons.play_arrow : Icons.pause),
                    onPressed: c.togglePause,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (s.hasMusic || s.ambientTitle != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ReasonIcons(
                                genre: s.book.genre,
                                weather: row.weather,
                                dayPart: row.dayPart,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                s.track?.title ?? '',
                                style: theme.textTheme.titleSmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (s.ambientTitle != null)
                                Text(
                                  s.ambientTitle!,
                                  style: theme.textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        if (s.ambientTitle != null)
                          IconButton(
                            key: const Key('toggle-ambient'),
                            tooltip: s.ambientOn ? '환경음 끄기' : '환경음 켜기',
                            icon: Icon(
                              s.ambientOn ? Icons.waves : Icons.volume_off,
                            ),
                            onPressed: c.toggleAmbient,
                          ),
                        if (s.hasMusic)
                          IconButton(
                            key: const Key('toggle-music'),
                            tooltip: s.musicOn ? '음악 끄기' : '음악 켜기',
                            icon: Icon(
                              s.musicOn ? Icons.music_note : Icons.music_off,
                            ),
                            onPressed: c.toggleMusic,
                          ),
                      ],
                    ),
                  ),
                ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    final args = await c.end();
                    if (context.mounted) {
                      context.go('/session/end', extra: args);
                    }
                  },
                  child: const Text('읽기 끝내기'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _hms(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}
