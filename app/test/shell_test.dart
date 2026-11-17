import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/router.dart' show tabs;
import 'package:sararak/shell.dart';

void main() {
  testWidgets('탭 순서는 서재, 홈, 기록이고 처음 선택은 홈', (t) async {
    final paths = [
      for (final b in tabs.branches) (b.routes.single as GoRoute).path,
    ];
    expect(paths, ['/library', '/', '/records']);

    // 실제 화면은 서버가 필요해서 같은 경로 순서로 빈 화면을 붙인다
    final router = GoRouter(
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(shell: shell),
          branches: [
            for (final p in paths)
              StatefulShellBranch(
                routes: [GoRoute(path: p, builder: (_, _) => Text('at $p'))],
              ),
          ],
        ),
      ],
    );
    await t.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await t.pumpAndSettle();

    final labels = t
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .map((d) => d.label);
    expect(labels, ['서재', '홈', '기록']);
    expect(
      t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(find.text('at /'), findsOneWidget);
  });

  testWidgets('아이콘 순서는 라우터의 탭 순서를 따른다', (t) async {
    final router = GoRouter(
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(shell: shell),
          branches: [
            for (final p in ['/', '/library', '/records'])
              StatefulShellBranch(
                routes: [GoRoute(path: p, builder: (_, _) => Text('at $p'))],
              ),
          ],
        ),
      ],
    );
    await t.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await t.pumpAndSettle();
    expect(
      t
          .widgetList<NavigationDestination>(find.byType(NavigationDestination))
          .map((d) => d.label),
      ['홈', '서재', '기록'],
    );
    await t.tap(find.text('서재'));
    await t.pumpAndSettle();
    expect(find.text('at /library'), findsOneWidget);
  });
}
