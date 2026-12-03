import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/widgets/book_cover.dart';
import '../../core/widgets/lp_disc.dart';
import '../../core/widgets/replay_button.dart';
import '../../core/widgets/yes24_credit.dart';
import '../finish/finish_form.dart';
import '../session/session_controller.dart';
import '../session/session_repository.dart';
import '../sound/replay.dart';
import '../sound/sound_types.dart';
import '../session/open_session.dart';
import 'add_book_screen.dart';
import 'book_actions.dart';
import 'book_repository.dart';
import 'library_data.dart';
import '../../core/widgets/reload_button.dart';
import 'soundtrack_strip.dart';

typedef BookReplay = ({List<Track> music, Track? ambient});

typedef _Loaded = ({
  MyBook book,
  List<PastSession> sessions,
  BookReplay? replay,
});

class _NotFound implements Exception {}

class BookScreen extends ConsumerStatefulWidget {
  const BookScreen({
    super.key,
    required this.isbn,
    this.loadBook,
    this.loadSessions,
    this.loadReplay,
  });

  final String isbn;
  final Future<MyBook?> Function()? loadBook;
  final Future<List<PastSession>> Function()? loadSessions;
  final Future<BookReplay> Function(PastSession)? loadReplay;

  @override
  ConsumerState<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends ConsumerState<BookScreen> {
  late Future<_Loaded> _data = _load();

  Future<_Loaded> _load() async {
    final repo = ref.read(sessionRepositoryProvider);
    final (book, sessions) = await (
      (widget.loadBook ?? () => myBook(widget.isbn))(),
      (widget.loadSessions ?? () => repo.endedSessions(isbn: widget.isbn))(),
    ).wait;
    if (book == null) throw _NotFound();
    final rep = representative(sessions);
    BookReplay? replay;
    try {
      if (rep != null) replay = await (widget.loadReplay ?? repo.replayOf)(rep);
    } catch (_) {} // 대표 소리만 숨기고 페이지는 연다
    return (book: book, sessions: sessions, replay: replay);
  }

  void _reload() => setState(() {
    _data = _load();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (context, snap) {
      final d = snap.data;
      return Scaffold(
        appBar: AppBar(actions: [if (d != null) _menu(d)]),
        body: snap.error is _NotFound
            ? const Center(child: Text('책을 찾을 수 없어요'))
            : snap.hasError && snap.connectionState == ConnectionState.done
            ? ReloadButton(onPressed: _reload)
            : snap.hasError
            ? const Center(child: CircularProgressIndicator())
            : d == null
            ? const Center(child: CircularProgressIndicator())
            : _body(d),
      );
    },
  );

  Widget _menu(_Loaded d) {
    final open = ref.watch(sessionControllerProvider)?.book.isbn == widget.isbn;
    return PopupMenuButton<String>(
      onSelected: (v) => v == 'genre' ? _pickGenre(d.book) : _delete(),
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'genre', child: Text('장르 변경')),
        PopupMenuItem(
          value: 'delete',
          enabled: !open,
          child: const Text('책 삭제'),
        ),
      ],
    );
  }

  Future<void> _pickGenre(MyBook b) async {
    final g = await askGenre(context, title: '장르 변경', current: b.genre);
    if (g == null) return;
    await _run(() => ref.read(bookActionsProvider).setGenre(b.isbn, g));
  }

  Future<bool> _confirm(
    String title, {
    String? body,
    required String ok,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(title),
          content: body == null ? null : Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(ok),
            ),
          ],
        ),
      ) ??
      false;

  /// 동작 실패는 스낵바, 성공하면 다시 읽는다.
  Future<bool> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('저장하지 못했습니다. 다시 시도해 주세요.')),
        );
      }
      return false;
    }
    if (mounted) _reload();
    return true;
  }

  Future<void> _delete() async {
    final actions = ref.read(bookActionsProvider);
    try {
      final n = await actions.sessionCount(widget.isbn);
      if (!mounted ||
          !await _confirm(
            '이 책을 지울까요?',
            body: n == 0 ? null : '읽은 기록 $n개도 함께 지워집니다.',
            ok: '지우기',
          )) {
        return;
      }
      await actions.delete(widget.isbn);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('지우지 못했습니다. 다시 시도해 주세요.')));
      }
      return;
    }
    if (mounted) context.go('/library');
  }

  Future<void> _finishSheet(MyBook b) => showFinishSheet(
    context,
    book: b,
    onSave: ({rating, review}) async {
      await ref
          .read(bookActionsProvider)
          .saveReview(b.isbn, rating: rating, review: review);
      if (mounted) _reload();
    },
  );

  Future<void> _finish(MyBook b) async {
    if (!await _confirm('다 읽은 책으로 표시할까요?', ok: '완독')) return;
    if (!await _run(() => ref.read(bookActionsProvider).finish(b))) return;
    if (!mounted) return;
    // finish로 바뀐 책을 다시 읽은 뒤 시트에 넘긴다
    try {
      final fresh = await (widget.loadBook ?? () => myBook(widget.isbn))();
      if (mounted) await _finishSheet(fresh ?? b);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('불러오지 못했습니다. 다시 시도해 주세요.')),
        );
      }
    }
  }

  Future<void> _openLink(String url) async {
    var ok = false;
    try {
      ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('열지 못했어요')));
    }
  }

  Widget _body(_Loaded d) {
    final b = d.book;
    final theme = Theme.of(context);
    final stats = bookStats(d.sessions);
    final finished = b.finishedAt != null;
    final status = [
      finished ? '완독' : '읽는 중',
      '세션 ${stats.count}회',
      '총 ${formatReadTime(stats.total)}',
      if (b.pages != null) '${b.pages}쪽',
    ].join(' | ');
    final link = b.link;
    final rep = representative(d.sessions);
    final replay = d.replay;
    final lastMusic = replay?.music.lastOrNull;
    return ListView(
      // 가로 모드 컷아웃과 아래 제스처 막대를 피한다
      padding: const EdgeInsets.all(16) + MediaQuery.paddingOf(context),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            BookCover(url: b.coverUrl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.title, style: theme.textTheme.titleLarge),
                  if (b.author != null) Text(b.author!),
                  const SizedBox(height: 8),
                  Text(status, style: theme.textTheme.bodySmall),
                  if (link != null)
                    TextButton(
                      onPressed: () => _openLink(link),
                      child: const Text('예스24에서 보기 >'),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (d.sessions.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('이 책의 사운드트랙', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SoundtrackStrip(sessions: d.sessions),
        ],
        if (rep != null && replay != null) ...[
          const SizedBox(height: 16),
          Row(
            spacing: 12,
            children: [
              LpDisc(
                coverUrl: lastMusic?.coverUrl,
                fallback: rep.mood.color,
                spinning: ref.watch(replayProvider)?.sessionId == rep.id,
                size: 56,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (lastMusic != null) Text(lastMusic.title),
                    if (replay.ambient != null)
                      Text(
                        replay.ambient!.label,
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              ReplayButton(session: rep),
            ],
          ),
        ],
        const SizedBox(height: 24),
        if (!finished)
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => openSession(context, b.isbn, book: b),
                  // 끝낸 세션이 없는 책은 처음 읽는 것
                  child: Text(stats.count == 0 ? '처음 읽기' : '이어 읽기'),
                ),
              ),
              Expanded(
                child: OutlinedButton(
                  // 세션이 열린 책은 끝내기에서 페이지로 완독한다
                  onPressed:
                      ref.watch(sessionControllerProvider)?.book.isbn == b.isbn
                      ? null
                      : () => _finish(b),
                  child: const Text('완독 처리'),
                ),
              ),
            ],
          )
        else if (b.rating == null && b.review == null)
          OutlinedButton(
            onPressed: () => _finishSheet(b),
            child: const Text('별점 남기기'),
          )
        else
          Semantics(
            button: true,
            label: [
              b.rating == null ? '별점 없음' : '별점 5개 중 ${b.rating}개',
              ?b.review,
            ].join(', '),
            hint: '고치기',
            onTap: () => _finishSheet(b),
            excludeSemantics: true,
            child: InkWell(
              onTap: () => _finishSheet(b),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Row(
                    children: [
                      for (var i = 1; i <= 5; i++)
                        Icon(
                          i <= (b.rating ?? 0) ? Icons.star : Icons.star_border,
                        ),
                    ],
                  ),
                  if (b.review != null) Text(b.review!),
                ],
              ),
            ),
          ),
        // 직접 입력한 책은 예스24에서 온 정보가 아니다
        if (!b.isbn.startsWith('manual-')) ...[
          const SizedBox(height: 24),
          const Yes24Credit(),
        ],
      ],
    );
  }
}
