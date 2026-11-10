// shortcut: 홈 계획(우선순위 2) 전까지 쓰는 임시 화면, 홈 구현 시 삭제
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../main.dart';
import 'book_repository.dart';

class TempHomeScreen extends StatefulWidget {
  const TempHomeScreen({super.key});

  @override
  State<TempHomeScreen> createState() => _TempHomeScreenState();
}

class _TempHomeScreenState extends State<TempHomeScreen> {
  late Future<List<MyBook>> _books = myReadingBooks();

  void _reload() => setState(() => _books = myReadingBooks());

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
