import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/widgets/lp_disc.dart';
import '../finish/finish_form.dart';
import '../library/book_actions.dart';
import 'end_input.dart';
import 'session_clock.dart';
import 'session_controller.dart' show sessionRepositoryProvider;
import 'session_local.dart';

typedef SaveFn = Future<bool> Function({int? endPage, bool? liked});

class EndScreen extends StatefulWidget {
  const EndScreen({
    super.key,
    required this.args,
    required this.onSave,
    required this.onReview,
    required this.onDone,
    required this.onLeave,
  });

  final EndArgs args;
  final SaveFn onSave;
  final Future<void> Function({int? rating, String? review}) onReview;
  final VoidCallback onDone;

  /// 저장 실패 뒤 나가기. 세션은 끝낸 시각에 멈춘 채 열려 있다.
  final VoidCallback onLeave;

  @override
  State<EndScreen> createState() => _EndScreenState();
}

class _EndScreenState extends State<EndScreen> {
  late final _page = TextEditingController(
    text: '${widget.args.endPage ?? widget.args.book.currentPage}',
  );
  late bool? _liked = widget.args.liked;
  bool _saving = false;
  bool _finishStep = false;

  /// 저장에 실패하면 나갈 수 있다. 끝낸 시각과 적던 값은 기기에 남아 다음에 이어 저장한다.
  bool _failed = false;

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
        setState(() {
          _saving = false;
          _failed = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('저장하지 못했습니다. 연결을 확인하고 다시 시도해 주세요.')),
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
    // 1분 미만이면 시간과 소리 평가는 남지 않으니 페이지만 받는다
    final short = a.readDuration < minSession;
    // 전체 페이지를 넘는 값은 저장하지 않는다(넘긴 값을 끝 페이지로 바꾸면 의도치 않게 완독된다)
    final typed = int.tryParse(_page.text);
    final over = pages != null && (typed ?? 0) > pages;
    // 시작보다 앞 페이지는 오타로 진도가 뒤로 가므로 막는다
    final start = a.row.startPage ?? a.book.currentPage;
    final under = typed != null && typed < start;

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
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _failed && !_saving) widget.onLeave();
      },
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
              if (short)
                Text(
                  '1분이 안 되어 읽은 시간은 기록하지 않아요',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              const SizedBox(height: 32),
              Text('어디까지 읽었나요?', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 8),
              TextField(
                controller: _page,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  errorText: over
                      ? '전체 $pages쪽보다 클 수 없어요'
                      : under
                      ? '시작한 $start쪽보다 작을 수 없어요'
                      : null,
                  prefixText: 'p. ',
                  suffixText: pages == null ? null : '/ $pages쪽 중',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              if (!short && a.trackTitle != null)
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
              if (!short)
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
                      selectedIcon: Icon(
                        Icons.thumb_down,
                        color: scheme.primary,
                      ),
                      icon: const Icon(Icons.thumb_down),
                      onPressed: () => _rate(false),
                    ),
                  ],
                ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: _saving || over || under
                    ? null
                    : () => _save(skip: false),
                child: const Text('저장'),
              ),
              TextButton(
                onPressed: _saving ? null : () => _save(skip: true),
                child: const Text('건너뛰기'),
              ),
              if (_failed)
                TextButton(
                  onPressed: _saving ? null : widget.onLeave,
                  child: const Text('나중에 저장하기'),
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
      onLeave: () {
        if (context.mounted) context.go('/');
      },
      onSave: ({endPage, liked}) async {
        final store = ref.read(sessionLocalProvider);
        try {
          final finished = await saveSession(
            repo: ref.read(sessionRepositoryProvider),
            row: a.row,
            book: a.book,
            endedAt: a.endedAt,
            endPage: endPage,
            liked: liked,
          );
          await store.write(null);
          return finished;
        } catch (_) {
          // 다시 열면 끝낸 시각에 멈춘 세션과 적던 값으로 이어 저장한다
          final prev = await store.read();
          await store.write(
            LocalSession(
              id: a.row.id,
              pausedMs: a.row.pausedMs,
              pausedAt: a.endedAt,
              musicOn: prev?.musicOn ?? true,
              ambientOn: prev?.ambientOn ?? true,
              endPage: endPage,
              liked: liked,
            ),
          );
          rethrow;
        }
      },
    );
  }
}
