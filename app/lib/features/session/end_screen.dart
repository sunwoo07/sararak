import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/widgets/lp_disc.dart';
import '../finish/finish_form.dart';
import '../library/book_actions.dart';
import 'end_input.dart';
import 'session_controller.dart' show sessionRepositoryProvider;

typedef SaveFn = Future<bool> Function({int? endPage, bool? liked});

class EndScreen extends StatefulWidget {
  const EndScreen({
    super.key,
    required this.args,
    required this.onSave,
    required this.onReview,
    required this.onDone,
  });

  final EndArgs args;
  final SaveFn onSave;
  final Future<void> Function({int? rating, String? review}) onReview;
  final VoidCallback onDone;

  @override
  State<EndScreen> createState() => _EndScreenState();
}

class _EndScreenState extends State<EndScreen> {
  late final _page = TextEditingController(
    text: '${widget.args.book.currentPage}',
  );
  bool? _liked;
  bool _saving = false;
  bool _finishStep = false;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  Future<void> _save({required bool skip}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final finished = await widget.onSave(
        endPage: skip
            ? null
            : parseEndPage(_page.text, totalPages: widget.args.book.pages),
        liked: skip ? null : _liked,
      );
      if (!mounted) return;
      if (finished) {
        setState(() => _finishStep = true);
      } else {
        widget.onDone();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('저장하지 못했습니다. 다시 시도해 주세요.')),
        );
      }
    }
  }

  void _rate(bool v) => setState(() => _liked = _liked == v ? null : v);

  @override
  Widget build(BuildContext context) {
    final a = widget.args;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pages = a.book.pages;

    if (_finishStep) {
      return PopScope(
        canPop: false,
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                child: FinishForm(
                  onSave: ({rating, review}) async {
                    await widget.onReview(rating: rating, review: review);
                    widget.onDone();
                  },
                  onSkip: widget.onDone,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                '오늘 읽은 시간',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              Text(
                formatReadTime(a.readDuration),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 32),
              Text('어디까지 읽었나요?', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 8),
              TextField(
                controller: _page,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  prefixText: 'p. ',
                  suffixText: pages == null ? null : '/ $pages쪽 중',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              if (a.trackTitle != null)
                Card(
                  child: ListTile(
                    leading: LpDisc(
                      coverUrl: a.coverUrl,
                      fallback: a.row.mood.color,
                      spinning: false,
                      size: 40,
                    ),
                    title: Text(a.trackTitle!),
                    subtitle: a.ambientTitle == null
                        ? null
                        : Text(a.ambientTitle!),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 16,
                children: [
                  IconButton.filledTonal(
                    tooltip: '소리가 좋았어요',
                    isSelected: _liked == true,
                    selectedIcon: Icon(Icons.thumb_up, color: scheme.primary),
                    icon: const Icon(Icons.thumb_up),
                    onPressed: () => _rate(true),
                  ),
                  IconButton.filledTonal(
                    tooltip: '소리가 별로였어요',
                    isSelected: _liked == false,
                    selectedIcon: Icon(Icons.thumb_down, color: scheme.primary),
                    icon: const Icon(Icons.thumb_down),
                    onPressed: () => _rate(false),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: _saving ? null : () => _save(skip: false),
                child: const Text('저장'),
              ),
              TextButton(
                onPressed: _saving ? null : () => _save(skip: true),
                child: const Text('건너뛰기'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// /session/end. 세션 화면이나 오래된 세션 복구가 extra로 EndArgs를 넘긴다.
class EndRoute extends ConsumerWidget {
  const EndRoute({super.key, required this.args});

  final EndArgs? args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = args;
    if (a == null) {
      // 앱 재시작 등으로 extra를 잃으면 홈에서 열린 세션을 다시 찾는다
      WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/'));
      return const Scaffold();
    }
    return EndScreen(
      args: a,
      onReview: ({rating, review}) => ref
          .read(bookActionsProvider)
          .saveReview(a.book.isbn, rating: rating, review: review),
      onDone: () {
        if (context.mounted) {
          context.go(a.next == null ? '/' : '/session/${a.next}');
        }
      },
      onSave: ({endPage, liked}) {
        return saveSession(
          repo: ref.read(sessionRepositoryProvider),
          row: a.row,
          book: a.book,
          endedAt: a.endedAt,
          endPage: endPage,
          liked: liked,
        );
      },
    );
  }
}
