import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/core/page_sound.dart';
import 'package:sararak/router.dart' show tabs;
import 'package:sararak/features/sound/replay.dart';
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

  testWidgets('홈이 아닌 탭에서 뒤로 가기는 홈 탭으로 간다', (t) async {
    final router = GoRouter(
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(shell: shell),
          branches: [
            for (final p in ['/library', '/', '/records'])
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
    await t.tap(find.text('기록'));
    await t.pumpAndSettle();
    expect(find.text('at /records'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('at /'), findsOneWidget);
    expect(
      t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
  });

  testWidgets('다른 탭으로 가면 다시 듣기를 멈춘다', (t) async {
    final replay = _PlayingReplay();
    final router = GoRouter(
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(shell: shell),
          branches: [
            for (final p in ['/library', '/', '/records'])
              StatefulShellBranch(
                routes: [GoRoute(path: p, builder: (_, _) => Text('at $p'))],
              ),
          ],
        ),
      ],
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [replayProvider.overrideWith(() => replay)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await t.pumpAndSettle();
    // 다시 듣기 중이면 어딘가에서 이미 읽어 만들어져 있다
    ProviderScope.containerOf(t.element(find.byType(AppShell)))
        .read(replayProvider);
    await t.tap(find.text('홈')); // 지금 탭은 멈추지 않는다
    await t.pumpAndSettle();
    expect(replay.stops, 0);
    await t.tap(find.text('기록'));
    await t.pumpAndSettle();
    expect(replay.stops, 1);
  });

  testWidgets('다른 탭으로 갈 때만 책장 소리를 낸다', (t) async {
    var plays = 0;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      pageSoundChannel,
      (call) async {
        if (call.method == 'play') plays++;
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        pageSoundChannel,
        null,
      ),
    );
    final router = GoRouter(
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(shell: shell),
          branches: [
            for (final p in ['/library', '/', '/records'])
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
    expect(plays, 0); // 처음 열릴 때는 내지 않는다
    await t.tap(find.text('홈')); // 지금 탭
    await t.pumpAndSettle();
    expect(plays, 0);
    await t.tap(find.text('서재'));
    await t.pumpAndSettle();
    expect(plays, 1);
    await t.binding.handlePopRoute(); // Android 뒤로 가기로 홈 탭
    await t.pumpAndSettle();
    expect(plays, 2);
  });

  test('네이티브 쪽이 없어도 소리 요청은 오류를 내지 않는다', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    playPageSound(); // 처리기가 없는 채널: MissingPluginException을 삼킨다
    await Future<void>.delayed(Duration.zero);
  });
}

class _PlayingReplay extends ReplayController {
  int stops = 0;

  @override
  ReplayState? build() => const ReplayState(sessionId: 's');

  @override
  Future<void> stop() async => stops++;
}
