import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sararak/features/library/book_repository.dart';
import 'package:sararak/features/library/library_screen.dart';

MyBook b(String isbn, {DateTime? finished, int? pages}) => MyBook(
  pages: pages,
  currentPage: 50,
  isbn: isbn,
  title: '책$isbn',
  addedAt: DateTime(2026),
  finishedAt: finished,
);

void main() {
  testWidgets('서재: 완독 탭은 완독 책만, 빈 상태 문구', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: LibraryScreen(
          loadBooks: () async => [b('1'), b('2', finished: DateTime(2026, 3))],
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('책1'), findsOneWidget);
    expect(find.text('책2'), findsNothing);
    await t.tap(find.text('완독'));
    await t.pumpAndSettle();
    expect(find.text('책2'), findsOneWidget);
    expect(find.text('책1'), findsNothing);
    expect(find.text('도서 정보 제공: 예스24'), findsOneWidget);
  });

  testWidgets('서재: 읽는 중 탭은 전체 페이지를 알 때만 진행 바', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: LibraryScreen(
          loadBooks: () async => [b('1', pages: 100), b('2')],
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('서재: 빈 상태 문구', (t) async {
    await t.pumpWidget(
      MaterialApp(home: LibraryScreen(loadBooks: () async => [])),
    );
    await t.pumpAndSettle();
    expect(find.text('책을 추가해 보세요'), findsOneWidget);
    await t.tap(find.text('완독'));
    await t.pumpAndSettle();
    expect(find.text('아직 다 읽은 책이 없어요'), findsOneWidget);
  });

  testWidgets('서재: 조회 실패하면 다시 불러오기', (t) async {
    var n = 0;
    await t.pumpWidget(
      MaterialApp(
        home: LibraryScreen(
          loadBooks: () async => n++ == 0 ? throw Exception('x') : [b('1')],
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('다시 불러오기'));
    await t.pumpAndSettle();
    expect(find.text('책1'), findsOneWidget);
  });

  testWidgets('서재: go로 돌아오면 다시 읽는다', (t) async {
    var loads = 0;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/library',
          builder: (_, _) => LibraryScreen(
            loadBooks: () async {
              loads++;
              return [];
            },
          ),
        ),
        GoRoute(path: '/book/:id', builder: (_, _) => const Scaffold()),
      ],
      initialLocation: '/library',
    );
    await t.pumpWidget(MaterialApp.router(routerConfig: router));
    await t.pumpAndSettle();
    expect(loads, 1);
    router.push('/book/x');
    await t.pumpAndSettle();
    router.go('/library');
    await t.pumpAndSettle();
    expect(loads, 2);
  });

  testWidgets('서재: 글꼴 배율 2배에서도 격자 칸이 넘치지 않는다', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      MaterialApp(
        home: LibraryScreen(
          loadBooks: () async => [b('1', pages: 100), b('2', pages: 100)],
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('책1'), findsOneWidget);
  });

  testWidgets('서재: 글꼴 배율이 크면 열을 줄인다', (t) async {
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    Future<double> rowOf(double scale, String isbn) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      await t.pumpWidget(
        MaterialApp(
          home: LibraryScreen(
            loadBooks: () async => [for (var i = 0; i < 3; i++) b('$i')],
          ),
        ),
      );
      await t.pumpAndSettle();
      return t.getTopLeft(find.text('책$isbn')).dy -
          t.getTopLeft(find.text('책0')).dy;
    }

    expect(await rowOf(1, '2'), 0); // 3열
    expect(await rowOf(2, '1'), 0); // 2열: 둘째 책은 같은 줄
    expect(await rowOf(2, '2'), greaterThan(0)); // 셋째 책은 다음 줄
    expect(await rowOf(3, '1'), greaterThan(0)); // 1열
    expect(t.takeException(), isNull);
  });

  testWidgets('서재: 진행은 막대 대신 글로 읽힌다', (t) async {
    final h = t.ensureSemantics();
    await t.pumpWidget(
      MaterialApp(
        home: LibraryScreen(loadBooks: () async => [b('1', pages: 200)]),
      ),
    );
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('25% 읽음')), findsOneWidget);
    h.dispose();
  });

  testWidgets('서재: 가로로 넓으면 열을 늘린다', (t) async {
    t.view.physicalSize = const Size(1000, 450);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: LibraryScreen(
          loadBooks: () async => [for (var i = 0; i < 6; i++) b('$i')],
        ),
      ),
    );
    await t.pumpAndSettle();
    // 6권이 한 줄에 놓인다
    expect(t.getTopLeft(find.text('책5')).dy, t.getTopLeft(find.text('책0')).dy);
  });
}
