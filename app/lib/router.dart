import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' show AuthState;
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import 'features/auth/login_screen.dart';
import 'features/credits/credits_screen.dart';
import 'features/library/add_book_screen.dart';
import 'features/home/home_screen.dart';
import 'features/library/book_repository.dart';
import 'features/library/book_screen.dart';
import 'features/library/library_screen.dart';
import 'features/records/records_screen.dart';
import 'features/session/end_input.dart';
import 'features/session/end_screen.dart';
import 'features/session/session_screen.dart';
import 'main.dart';
import 'shell.dart';

final router = GoRouter(
  refreshListenable: _AuthRefresh(),
  redirect: (context, state) {
    final loggedIn = supabase.auth.currentSession != null;
    final atLogin = state.matchedLocation == '/login';
    if (!loggedIn) return atLogin ? null : '/login';
    return atLogin ? '/' : null;
  },
  routes: [
    GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
    tabs,
    GoRoute(path: '/add', builder: (_, _) => const AddBookScreen()),
    credits,
    // '/session/:isbn'보다 먼저 와야 'end'가 isbn으로 잡히지 않는다
    GoRoute(
      path: '/session/end',
      builder: (_, state) => EndRoute(args: state.extra as EndArgs?),
    ),
    GoRoute(
      path: '/session/:isbn',
      builder: (_, state) => SessionScreen(
        isbn: state.pathParameters['isbn']!,
        book: state.extra as MyBook?,
      ),
    ),
    GoRoute(
      path: '/book/:isbn',
      builder: (_, state) => BookScreen(isbn: state.pathParameters['isbn']!),
    ),
  ],
);

final credits = GoRoute(
  path: '/credits',
  builder: (_, _) => const CreditsScreen(),
);

/// 하단 탭. 서재, 홈, 기록 순이고 첫 위치 '/'가 가운데 홈을 연다
final tabs = StatefulShellRoute.indexedStack(
  builder: (_, _, shell) => AppShell(shell: shell),
  branches: [
    StatefulShellBranch(
      routes: [
        GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
      ],
    ),
    StatefulShellBranch(
      routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(path: '/records', builder: (_, _) => const RecordsScreen()),
      ],
    ),
  ],
);

/// 로그인, 로그아웃, 이메일 인증 딥링크 복귀 시 redirect를 다시 평가한다.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh() {
    _sub = supabase.auth.onAuthStateChange.listen(
      (_) => notifyListeners(),
      onError: (_) {}, // 오프라인 등 네트워크 오류: 세션 상태는 그대로
    );
  }

  late final StreamSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
