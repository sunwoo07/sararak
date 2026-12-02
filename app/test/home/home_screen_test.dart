import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sararak/features/home/home_screen.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

MyBook book(String isbn, String title, {DateTime? lastReadAt}) => MyBook(
  isbn: isbn,
  title: title,
  addedAt: DateTime(2026, 11, 1),
  author: '저자',
  pages: 200,
  currentPage: 50,
  lastReadAt: lastReadAt,
);

Future<void> pump(
  WidgetTester t, {
  Future<List<MyBook>> Function()? books,
  DateTime? now,
  List<PastSession> sessions = const [],
  double textScale = 1,
}) async {
  await t.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: HomeScreen(
          loadBooks: books ?? () async => [],
          loadSessions: (_) async => sessions,
          now: () => now ?? DateTime(2026, 11, 17, 19),
        ),
      ),
    ),
  );
  await t.pump();
}

void main() {
  testWidgets('읽는 중인 책이 없으면 책 추가하기, 다른 책 영역 없음', (t) async {
    await pump(t);
    expect(find.text('책 추가하기'), findsOneWidget);
    expect(find.text('읽는 중인 다른 책'), findsNothing);
  });

  testWidgets('가장 최근에 읽은 책이 카드에, 나머지는 아래 줄에', (t) async {
    await pump(
      t,
      books: () async => [
        book('1', '예전 책', lastReadAt: DateTime(2026, 11, 1)),
        book('2', '최근 책', lastReadAt: DateTime(2026, 11, 16)),
      ],
    );
    expect(find.text('최근 책'), findsOneWidget);
    expect(find.text('예전 책'), findsNothing);
    expect(find.text('읽기 시작'), findsOneWidget);
    expect(find.text('p.50 / 200'), findsOneWidget);
    expect(find.text('읽는 중인 다른 책'), findsOneWidget);
  });

  testWidgets('조회 실패면 다시 불러오기, 누르면 다시 조회', (t) async {
    var calls = 0;
    await pump(
      t,
      books: () async {
        calls++;
        throw Exception('x');
      },
    );
    expect(calls, 1);
    expect(find.bySemanticsLabel('사라락'), findsOneWidget);
    expect(find.byIcon(Icons.logout), findsOneWidget);
    await t.tap(find.text('다시 불러오기'));
    await t.pump();
    expect(calls, 2);
  });

  testWidgets('다른 화면에 갔다가 홈으로 돌아오면 다시 읽는다', (t) async {
    var loads = 0;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => HomeScreen(
            loadBooks: () async {
              loads++;
              return [];
            },
            loadSessions: (_) async => const [],
            now: () => DateTime(2026, 11, 17, 19),
          ),
        ),
        GoRoute(path: '/other', builder: (_, _) => const Text('other')),
      ],
    );
    await t.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await t.pumpAndSettle();
    expect(loads, 1);
    router.push('/other');
    await t.pumpAndSettle();
    router.pop();
    await t.pumpAndSettle();
    expect(loads, 2);
  });

  testWidgets('로그아웃은 확인을 받고, 취소하면 그대로', (t) async {
    await pump(t);
    await t.tap(find.byTooltip('로그아웃'));
    await t.pumpAndSettle();
    expect(find.text('로그아웃할까요?'), findsOneWidget);
    // 세션이 없으면 세션 안내는 없다
    expect(find.textContaining('읽던 세션'), findsNothing);
    await t.tap(find.text('취소'));
    await t.pumpAndSettle();
    expect(find.text('로그아웃할까요?'), findsNothing);
    expect(find.byTooltip('로그아웃'), findsOneWidget);
  });

  testWidgets('제목 옆에 날짜와 시간대', (t) async {
    await pump(t, now: DateTime(2026, 11, 17, 19));
    expect(find.text('이어서 읽을까요?'), findsOneWidget);
    expect(find.text('11월 17일 저녁'), findsOneWidget);
  });

  testWidgets('잔디는 달마다 한 줄, 같은 열은 같은 요일', (t) async {
    await pump(t, now: DateTime(2026, 11, 17, 19));
    Offset at(int r, int d) =>
        t.getTopLeft(find.byKey(ValueKey('grass-$r-$d')));
    // 9/6, 10/4, 11/8은 모두 일요일, 같은 열(7)
    expect(at(0, 6).dx, at(2, 8).dx);
    expect(at(1, 4).dx, at(2, 8).dx);
    expect(at(2, 8).dy, greaterThan(at(0, 6).dy));
    expect(find.byKey(const ValueKey('grass-2-17')), findsOneWidget);
    expect(find.byKey(const ValueKey('grass-2-18')), findsNothing);
  });

  testWidgets('잔디가 제목 줄 위에', (t) async {
    await pump(t);
    expect(
      t.getTopLeft(find.byKey(const ValueKey('grass-2-17'))).dy,
      lessThan(t.getTopLeft(find.text('이어서 읽을까요?')).dy),
    );
  });

  testWidgets('재시도 중에는 가운데 로딩 표시', (t) async {
    var fail = true;
    final c = Completer<List<MyBook>>();
    await pump(
      t,
      books: () {
        if (fail) return Future.error(Exception('x'));
        return c.future;
      },
    );
    fail = false;
    await t.tap(find.text('다시 불러오기'));
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('다시 불러오기'), findsNothing);
    c.complete([]);
    await t.pump();
  });

  group('잔디 폭', () {
    Future<void> sized(
      WidgetTester t,
      double width, {
      double textScale = 1,
    }) async {
      t.view.physicalSize = Size(width, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await pump(
        t,
        now: DateTime(2026, 11, 17, 19),
        textScale: textScale,
        sessions: [
          PastSession(
            id: 's',
            isbn: 'a',
            startedAt: DateTime(2026, 11, 16, 20),
            endedAt: DateTime(2026, 11, 16, 21),
            pausedMs: 0,
            mood: Mood.calm,
            dayPart: DayPart.evening,
            ambientKey: 'k',
            trackCount: 0,
          ),
        ],
      );
      expect(t.takeException(), isNull);
      // 목록 좌우 여백 16씩을 뺀 폭을 꽉 채운다.
      expect(t.getSize(find.byKey(const ValueKey('grass'))).width, width - 32);
      expect(
        t.getBottomRight(find.byKey(const ValueKey('grass-0-30'))).dx,
        lessThanOrEqualTo(width - 16),
      );
    }

    testWidgets('360dp: 넘침 없이 꽉 차고 월 라벨과 요약 라벨', (t) async {
      await sized(t, 360);
      for (final m in ['9월', '10월', '11월']) {
        expect(find.text(m), findsOneWidget);
      }
      expect(find.text('일'), findsWidgets);
      expect(find.text('월'), findsNothing); // 좁으면 일요일 열에만
      expect(find.bySemanticsLabel('최근 3개월 독서 기록, 읽은 날 1일'), findsOneWidget);
    });

    testWidgets('큰 화면: 넘침 없이 꽉 차고 요일 머리줄 전부', (t) async {
      await sized(t, 1200);
      expect(find.text('월'), findsWidgets);
    });

    testWidgets('글꼴 배율 2배에서도 넘침 없음', (t) async {
      await sized(t, 360, textScale: 2);
      expect(find.text('11월'), findsOneWidget);
    });
  });
}
