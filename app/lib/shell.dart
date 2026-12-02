import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/page_sound.dart';
import 'features/library/book_repository.dart';
import 'features/session/end_input.dart';
import 'features/session/resume.dart';
import 'features/session/session_clock.dart';
import 'features/session/session_controller.dart';
import 'features/sound/replay.dart';

/// 앱이 꺼졌다 켜진 경우: 열린 세션을 이어가거나, 너무 오래됐으면 끝내기로.
/// 오프라인으로 시작해 실패하면 홈의 다시 불러오기에서 다시 부른다.
Future<void> resumeOpenSession(BuildContext context, WidgetRef ref) async {
  if (ref.read(sessionControllerProvider) != null) return;
  try {
    final repo = ref.read(sessionRepositoryProvider);
    final row = await repo.openSession();
    if (row == null) return;
    final book = await myBook(row.isbn);
    if (book == null || !context.mounted) return;
    final now = DateTime.now();
    final stale = now.difference(row.startedAt) > staleAfter;
    final action = decideResume(
      row: row,
      now: now,
      lastPlayedAt: stale ? await repo.lastPlayedAt(row.id) : null,
    );
    if (!context.mounted || ref.read(sessionControllerProvider) != null) return;
    switch (action) {
      case EndStale(:final endedAt):
        context.go(
          '/session/end',
          extra: EndArgs(row: row, book: book, endedAt: endedAt),
        );
      case ResumeSession():
        await ref.read(sessionControllerProvider.notifier).restore(row, book);
        if (context.mounted) context.push('/session/${row.isbn}');
    }
  } catch (_) {
    // 복구 실패는 화면 사용을 막지 않는다
  }
}

/// 하단 탭 틀. 로그인 후 처음 그려질 때 열린 세션 복구를 한 번 한다.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  StreamSubscription<bool>? _clicks;

  @override
  void initState() {
    super.initState();
    resumeOpenSession(context, ref);
    // 미디어 알림을 누르면 보던 화면이 아니라 세션 화면으로
    _clicks = AudioService.notificationClicked.listen((clicked) {
      final open = ref.read(sessionControllerProvider);
      if (!clicked || open == null || !mounted) return;
      final router = GoRouter.of(context);
      final path = '/session/${open.book.isbn}';
      if (router.state.matchedLocation != path) router.push(path);
    });
  }

  @override
  void dispose() {
    _clicks?.cancel();
    super.dispose();
  }

  void _select(int i) {
    if (i != widget.shell.currentIndex) {
      playPageSound();
      if (ref.read(replayProvider.exists)) {
        ref.read(replayProvider.notifier).stop();
      }
    }
    widget.shell.goBranch(i, initialLocation: i == widget.shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final home = widget.shell.route.branches.indexWhere(
      (b) => (b.routes.first as GoRoute).path == '/',
    );
    final atHome = widget.shell.currentIndex == home;
    // Android 뒤로 가기: 다른 탭에서는 홈 탭으로, 홈 탭에서만 앱을 닫는다
    return PopScope(
      canPop: atHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !atHome) _select(home);
      },
      child: Scaffold(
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
