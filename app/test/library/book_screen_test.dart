import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/core/widgets/lp_disc.dart';
import 'package:sararak/features/library/book_actions.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/library/book_screen.dart';
import 'package:sararak/features/library/soundtrack_strip.dart';
import 'package:sararak/features/session/session_controller.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

MyBook book({
  DateTime? finished,
  int? rating,
  String? review,
  String isbn = 'A',
  int? pages,
  Genre? genre,
}) => MyBook(
  genre: genre,
  rating: rating,
  review: review,
  pages: pages,
  isbn: isbn,
  title: '제목',
  author: '저자',
  addedAt: DateTime(2026),
  finishedAt: finished,
);

PastSession past({bool? liked}) => PastSession(
  id: 's',
  isbn: 'A',
  startedAt: DateTime(2026, 1, 1, 10),
  endedAt: DateTime(2026, 1, 1, 11),
  pausedMs: 0,
  mood: Mood.calm,
  dayPart: DayPart.day,
  ambientKey: 'rain',
  trackCount: 0,
  liked: liked,
);

class _Open extends SessionController {
  @override
  SessionState? build() => SessionState(
    row: SessionRow(
      id: 'o',
      isbn: 'A',
      startedAt: DateTime(2026),
      mood: Mood.calm,
      dayPart: DayPart.day,
      ambientKey: 'rain',
    ),
    book: book(),
  );
}

class _FakeActions implements BookActions {
  final finished = <String>[];

  @override
  Future<void> finish(MyBook b) async => finished.add(b.isbn);

  @override
  Future<int> sessionCount(String isbn) async => 0;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> pump(
  WidgetTester t, {
  MyBook? b,
  BookActions? actions,
  List<PastSession> sessions = const [],
  bool open = false,
  Future<BookReplay> Function(PastSession)? loadReplay,
}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        if (open) sessionControllerProvider.overrideWith(_Open.new),
        if (actions != null) bookActionsProvider.overrideWithValue(actions),
      ],
      child: MaterialApp(
        home: BookScreen(
          isbn: 'A',
          loadBook: () async => b ?? book(),
          loadSessions: () async => sessions,
          loadReplay: loadReplay,
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('책 상세: 세션이 없으면 사운드트랙 제목이 없다', (t) async {
    await pump(t);
    expect(find.text('이 책의 사운드트랙'), findsNothing);
    expect(find.byType(SoundtrackStrip), findsNothing);
  });

  testWidgets('책 상세: 좋아요 세션이 있으면 대표 소리를 보여준다', (t) async {
    await pump(
      t,
      sessions: [past(liked: true)],
      loadReplay: (_) async => (
        music: [
          const Track(
            id: 't',
            kind: 'music',
            title: '곡 이름',
            url: 'u',
            moods: [],
          ),
        ],
        ambient: const Track(
          id: 'a',
          kind: 'ambient',
          title: '빗소리',
          url: 'u',
          moods: [],
        ),
      ),
    );
    expect(find.byType(LpDisc), findsOneWidget);
    expect(find.text('곡 이름'), findsOneWidget);
    expect(find.text('빗소리'), findsOneWidget);
  });

  testWidgets('책 상세: 대표 소리를 못 불러와도 페이지는 열린다', (t) async {
    await pump(
      t,
      sessions: [past(liked: true)],
      loadReplay: (_) async => throw Exception('x'),
    );
    expect(find.text('제목'), findsOneWidget);
    expect(find.byType(LpDisc), findsNothing);
  });

  testWidgets('책 상세: 완독 책은 별과 감상을 보여준다', (t) async {
    await pump(
      t,
      b: book(finished: DateTime(2026, 2), rating: 4, review: '좋았다'),
    );
    expect(find.byIcon(Icons.star), findsNWidgets(4));
    expect(find.byIcon(Icons.star_border), findsOneWidget);
    expect(find.text('좋았다'), findsOneWidget);
    expect(find.text('별점 남기기'), findsNothing);
  });

  testWidgets('책 상세: 세션이 있으면 상태 줄과 사운드트랙', (t) async {
    await pump(t, sessions: [past()]);
    expect(find.text('읽는 중 | 세션 1회 | 총 1시간'), findsOneWidget);
    expect(find.text('이 책의 사운드트랙'), findsOneWidget);
  });

  testWidgets('책 상세: 좋아요 세션이 없으면 대표 소리 없음', (t) async {
    await pump(t, sessions: [past(liked: false)]);
    expect(find.byType(LpDisc), findsNothing);
  });

  testWidgets('책 상세: 열린 세션의 책이면 책 삭제가 비활성', (t) async {
    await pump(t, open: true);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    final item = t.widget<PopupMenuItem<String>>(
      find.widgetWithText(PopupMenuItem<String>, '책 삭제'),
    );
    expect(item.enabled, isFalse);
  });

  testWidgets('책 상세: 열린 세션의 책이면 완독 처리가 비활성', (t) async {
    await pump(t, open: true, sessions: [past()]);
    final btn = t.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, '완독 처리'),
    );
    expect(btn.onPressed, isNull);
  });

  testWidgets('책 상세: 완독 책에는 이어 읽기가 없다', (t) async {
    await pump(t, b: book(finished: DateTime(2026, 2)));
    expect(find.text('이어 읽기'), findsNothing);
    expect(find.text('별점 남기기'), findsOneWidget);
  });

  testWidgets('책 상세: 세션이 없는 책은 처음 읽기', (t) async {
    await pump(t);
    expect(find.text('처음 읽기'), findsOneWidget);
    expect(find.text('이어 읽기'), findsNothing);
  });

  testWidgets('책 상세: 읽은 적 있으면 이어 읽기와 완독 처리', (t) async {
    await pump(t, sessions: [past()]);
    expect(find.text('이어 읽기'), findsOneWidget);
    expect(find.text('완독 처리'), findsOneWidget);
  });

  testWidgets('책 상세: 완독 처리를 확정하면 finish 후 별점 시트', (t) async {
    final fake = _FakeActions();
    await pump(t, actions: fake);
    await t.tap(find.text('완독 처리'));
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('완독')),
    );
    await t.pumpAndSettle();
    expect(fake.finished, ['A']);
    expect(find.text('다 읽었어요'), findsOneWidget);
  });

  testWidgets('책 상세: 책이 없으면 찾을 수 없다는 문구', (t) async {
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: BookScreen(
            isbn: 'A',
            loadBook: () async => null,
            loadSessions: () async => [],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('책을 찾을 수 없어요'), findsOneWidget);
    expect(find.text('다시 불러오기'), findsNothing);
  });

  testWidgets('책 상세: 세션이 없어도 세션 수와 시간, 전체 페이지를 보인다', (t) async {
    await pump(t, b: book(pages: 300));
    expect(find.text('읽는 중 | 세션 0회 | 총 0분 | 300쪽'), findsOneWidget);
  });

  testWidgets('책 상세: 직접 입력한 책에는 예스24 표기가 없다', (t) async {
    await pump(t, b: book(isbn: 'manual-1'));
    expect(find.textContaining('예스24'), findsNothing);
  });

  testWidgets('책 상세: 별점과 감상을 한 버튼으로 읽는다', (t) async {
    final h = t.ensureSemantics();
    await pump(t, b: book(finished: DateTime(2026, 2), rating: 2));
    expect(find.bySemanticsLabel('별점 5개 중 2개'), findsOneWidget);
    h.dispose();
  });

  testWidgets('책 상세: 장르 창에 제목과 현재 장르 선택 상태', (t) async {
    final h = t.ensureSemantics();
    await pump(t, b: book(genre: Genre.mystery));
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('장르 변경'));
    await t.pumpAndSettle();
    expect(find.text('장르 변경'), findsOneWidget);
    expect(
      t
          .widget<ListTile>(find.widgetWithText(ListTile, Genre.mystery.label))
          .selected,
      isTrue,
    );
    h.dispose();
  });

  testWidgets('책 상세: 기록이 없으면 삭제 확인에 기록 문구가 없다', (t) async {
    await pump(t, actions: _FakeActions());
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('책 삭제'));
    await t.pumpAndSettle();
    expect(find.text('이 책을 지울까요?'), findsOneWidget);
    expect(find.textContaining('읽은 기록'), findsNothing);
  });
}
