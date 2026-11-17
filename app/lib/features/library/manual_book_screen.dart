import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../sound/sound_types.dart';
import 'add_book_screen.dart';

/// YES24에서 찾지 못한 책을 직접 적는 화면
class ManualBookScreen extends StatefulWidget {
  const ManualBookScreen({super.key, this.initialTitle, required this.add});

  final String? initialTitle;
  final Future<void> Function({
    required String title,
    String? author,
    int? pages,
    required Genre genre,
  })
  add;

  @override
  State<ManualBookScreen> createState() => _ManualBookScreenState();
}

class _ManualBookScreenState extends State<ManualBookScreen> {
  late final _title = TextEditingController(
    text: widget.initialTitle == null || widget.initialTitle!.length <= 200
        ? widget.initialTitle
        : widget.initialTitle!.substring(0, 200),
  );
  final _author = TextEditingController();
  final _pages = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _pages.dispose();
    super.dispose();
  }

  int? get _pageCount => int.tryParse(_pages.text);
  bool get _pagesInvalid => _pageCount == 0;
  bool get _canNext =>
      _title.text.trim().isNotEmpty && !_pagesInvalid && !_busy;

  Future<void> _next() async {
    final genre = await askGenre(context);
    if (genre == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final author = _author.text.trim();
      await widget.add(
        title: _title.text.trim(),
        author: author.isEmpty ? null : author,
        pages: _pageCount,
        genre: genre,
      );
      if (!mounted) return;
      final nav = Navigator.of(context);
      nav.pop(); // 직접 입력
      nav.pop(); // 책 추가
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('불러오지 못했습니다. 잠시 후 다시 시도해 주세요.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('직접 입력')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            maxLength: 200,
            autofocus: true,
            decoration: const InputDecoration(labelText: '제목'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _author,
            maxLength: 100,
            decoration: const InputDecoration(labelText: '저자 (선택)'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _pages,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(5),
            ],
            decoration: InputDecoration(
              labelText: '전체 페이지 (선택)',
              errorText: _pagesInvalid ? '1 이상으로 적어 주세요' : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _canNext ? _next : null,
            child: const Text('다음'),
          ),
        ],
      ),
    );
  }
}
