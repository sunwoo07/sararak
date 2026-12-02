import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/features/credits/credits_screen.dart';
import 'package:sararak/features/home/home_screen.dart';
import 'package:sararak/router.dart' show credits;

void main() {
  testWidgets('연주곡과 환경음을 나눠 곡마다 작가, 라이선스, 링크를 그린다', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: CreditsScreen(
          load: () async => [
            {
              'kind': 'music',
              'title': 'Carefree',
              'artist': 'Kevin MacLeod',
              'license': 'CC BY',
              'source_url': 'https://incompetech.com/a',
            },
            {
              'kind': 'ambient',
              'title': 'Rain',
              'artist': null,
              'license': 'CC0',
              'source_url': null,
            },
          ],
        ),
      ),
    );
    await t.pump();

    expect(find.text('연주곡'), findsOneWidget);
    expect(find.text('환경음'), findsOneWidget);
    expect(find.text('Kevin MacLeod, CC BY 4.0'), findsOneWidget);
    expect(find.text('CC0'), findsOneWidget);
    expect(find.text('CC BY 4.0 라이선스 원문'), findsOneWidget);
    // 출처가 있는 곡과 라이선스 원문만 링크
    expect(find.byIcon(Icons.open_in_new), findsNWidgets(2));
    expect(
      t.widget<ListTile>(find.widgetWithText(ListTile, 'Rain')).onTap,
      isNull,
    );
    await t.scrollUntilVisible(find.text('오픈소스 라이선스'), 100);
    expect(find.text('오픈소스 라이선스'), findsOneWidget);
  });

  testWidgets('음원 목록을 못 읽어도 안내와 그 밖에 항목은 보이고 다시 읽는다', (t) async {
    var calls = 0;
    await t.pumpWidget(
      MaterialApp(
        home: CreditsScreen(
          load: () async {
            calls++;
            if (calls == 1) throw Exception('offline');
            return [];
          },
        ),
      ),
    );
    await t.pump();
    expect(find.text('불러오지 못했어요. 인터넷 연결을 확인해 주세요.'), findsOneWidget);
    expect(find.text('도서 정보'), findsOneWidget);
    await t.tap(find.text('다시 불러오기'));
    await t.pump();
    expect(calls, 2);
    expect(find.text('다시 불러오기'), findsNothing);
  });

  testWidgets('홈 머리줄의 출처 버튼이 /credits를 연다', (t) async {
    expect(credits.path, '/credits');
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => HomeScreen(
            loadBooks: () async => [],
            loadSessions: (_) async => [],
          ),
        ),
        GoRoute(path: credits.path, builder: (_, _) => const Text('출처 화면')),
      ],
    );
    await t.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await t.pump();
    await t.tap(find.byTooltip('출처'));
    await t.pumpAndSettle();
    expect(find.text('출처 화면'), findsOneWidget);
  });
}
