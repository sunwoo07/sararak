import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/library/book_repository.dart';
import 'features/session/end_input.dart';
import 'features/session/resume.dart';
import 'features/session/session_clock.dart';
import 'features/session/session_controller.dart';
import 'features/sound/replay.dart';

/// 하단 탭 틀. 로그인 후 처음 그려질 때 열린 세션 복구를 한 번 한다.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  @override
  void initState() {
    super.initState();
    _resumeOpenSession();
  }

  /// 앱이 꺼졌다 켜진 경우: 열린 세션을 이어가거나, 너무 오래됐으면 끝내기로
  Future<void> _resumeOpenSession() async {
    if (ref.read(sessionControllerProvider) != null) return;
    try {
      final repo = ref.read(sessionRepositoryProvider);
      final row = await repo.openSession();
      if (row == null) return;
      final book = await myBook(row.isbn);
      if (book == null || !mounted) return;
      final now = DateTime.now();
      final stale = now.difference(row.startedAt) > staleAfter;
      final action = decideResume(
        row: row,
        now: now,
        lastPlayedAt: stale ? await repo.lastPlayedAt(row.id) : null,
      );
      if (!mounted) return;
      switch (action) {
        case EndStale(:final endedAt):
          context.go(
            '/session/end',
            extra: EndArgs(row: row, book: book, endedAt: endedAt),
          );
        case ResumeSession():
          await ref.read(sessionControllerProvider.notifier).restore(row, book);
          if (mounted) context.push('/session/${row.isbn}');
      }
    } catch (_) {
      // 복구 실패는 화면 사용을 막지 않는다
    }
  }

  void _select(int i) {
    // shortcut: riverpod 3.5.0은 대체 API(provider.exist)를 아직 공개하지 않음, 공개되면 교체
    // ignore: deprecated_member_use
    if (i != widget.shell.currentIndex && ref.exists(replayProvider)) {
      ref.read(replayProvider.notifier).stop();
    }
    widget.shell.goBranch(i, initialLocation: i == widget.shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: widget.shell.currentIndex,
        onDestinationSelected: _select,
        // 순서는 라우터의 탭 가지에서 읽는다. 따로 적으면 핫 리로드 때 아이콘과 화면이 어긋난다.
        destinations: [
          for (final b in widget.shell.route.branches)
            _destinations[(b.routes.first as GoRoute).path]!,
        ],
      ),
    );
  }
}

// 선택된 탭은 채운 아이콘, 나머지는 외곽선
const _destinations = {
  '/library': NavigationDestination(
    icon: Icon(Icons.menu_book_outlined),
    selectedIcon: Icon(Icons.menu_book),
    label: '서재',
  ),
  '/': NavigationDestination(
    icon: Icon(Icons.home_outlined),
    selectedIcon: Icon(Icons.home),
    label: '홈',
  ),
  '/records': NavigationDestination(
    icon: Icon(Icons.calendar_month_outlined),
    selectedIcon: Icon(Icons.calendar_month),
    label: '기록',
  ),
};
