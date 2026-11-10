// shortcut: 홈 계획(우선순위 2) 전까지 쓰는 임시 화면, 홈 구현 시 삭제
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../main.dart';
import '../session/end_input.dart';
import '../session/session_clock.dart';
import '../session/session_controller.dart';
import 'book_repository.dart';

class TempHomeScreen extends ConsumerStatefulWidget {
  const TempHomeScreen({super.key});

  @override
  ConsumerState<TempHomeScreen> createState() => _TempHomeScreenState();
}

class _TempHomeScreenState extends ConsumerState<TempHomeScreen> {
  late Future<List<MyBook>> _books = myReadingBooks();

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
      if (DateTime.now().difference(row.startedAt) > staleAfter) {
        final guess = staleEndAt(
          startedAt: row.startedAt,
          lastPlayedAt: await repo.lastPlayedAt(row.id),
        );
        final now = DateTime.now();
        // 멈춘 채 꺼졌으면 멈춘 시각, 추정이 지금보다 늦으면 지금
        final endedAt = row.pausedAt ?? (guess.isAfter(now) ? now : guess);
        if (!mounted) return;
        context.go(
          '/session/end',
          extra: EndArgs(row: row, book: book, endedAt: endedAt),
        );
        return;
      }
      await ref.read(sessionControllerProvider.notifier).restore(row, book);
      if (mounted) context.push('/session/${row.isbn}');
    } catch (_) {
      // 복구 실패는 홈 사용을 막지 않는다
    }
  }

  void _reload() => setState(() {
    _books = myReadingBooks();
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('읽는 중'),
        actions: [
          IconButton(
            tooltip: '로그아웃',
            icon: const Icon(Icons.logout),
            onPressed: () => supabase.auth.signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: '책 추가',
        onPressed: () async {
          await context.push('/add');
          _reload();
        },
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder(
        future: _books,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: TextButton(
                onPressed: _reload,
                child: const Text('다시 불러오기'),
              ),
            );
          }
          final books = snap.data;
          if (books == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (books.isEmpty) return const Center(child: Text('책을 추가해 보세요'));
          return ListView(
            children: [
              const ListTile(dense: true, title: Text('도서 정보 제공: 예스24')),
              for (final b in books)
                ListTile(
                  leading: b.coverUrl == null
                      ? const Icon(Icons.menu_book)
                      : Image.network(b.coverUrl!, width: 40),
                  title: Text(b.title),
                  subtitle: Text(b.author ?? ''),
                  onTap: () => context.push('/session/${b.isbn}'),
                ),
            ],
          );
        },
      ),
    );
  }
}
