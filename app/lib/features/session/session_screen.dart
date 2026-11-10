import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../library/book_repository.dart';
import 'lp_disc.dart';
import 'session_clock.dart';
import 'session_controller.dart';

/// 탭 없는 전체 화면. 나가려면 "읽기 끝내기".
class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({super.key, required this.isbn});

  final String isbn;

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
      final book = await myBook(widget.isbn);
      if (book == null) throw StateError('서재에 없는 책');
      await ref.read(sessionControllerProvider.notifier).begin(book);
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
    final reasons = [
      s.book.genre?.icon,
      row.weather?.icon,
      row.dayPart.icon,
    ].nonNulls;

    return PopScope(
      canPop: false,
      child: Scaffold(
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
                      _Cover(url: s.book.coverUrl),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Text(s.book.title, style: theme.textTheme.titleMedium),
                if (s.book.author != null)
                  Text(s.book.author!, style: theme.textTheme.bodySmall),
                // YES24 Open API 이용 조건: 출처 표기
                Text(
                  '도서 정보 예스24',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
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
                if (s.hasMusic)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _ReasonChip(icons: reasons.toList()),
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
                      final args = c.endArgs();
                      await c.stop();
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
      ),
    );
  }
}

String _hms(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}

class _Cover extends StatelessWidget {
  const _Cover({required this.url});
  final String? url;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.menu_book, size: 48),
    );
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 130,
        height: 186,
        child: url == null
            ? placeholder
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}

/// 선곡 이유: 장르, 날씨, 시간대 아이콘만
class _ReasonChip extends StatelessWidget {
  const _ReasonChip({required this.icons});
  final List<IconData> icons;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [for (final i in icons) Icon(i, size: 16)],
      ),
    );
  }
}
