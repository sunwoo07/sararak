import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../main.dart';
import '../library/book_repository.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<MyBook>> _books = _load();

  static Future<List<MyBook>> _load() async => sortReading(await myBooks());

  void _reload() => setState(() {
    _books = _load();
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
