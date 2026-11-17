import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/finish/finish_form.dart';

Widget _app({
  int? rating,
  String? review,
  Future<void> Function({int? rating, String? review})? onSave,
  VoidCallback? onSkip,
}) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: FinishForm(
        initialRating: rating,
        initialReview: review,
        onSave: onSave ?? ({rating, review}) async {},
        onSkip: onSkip ?? () {},
      ),
    ),
  ),
);

int _filled(WidgetTester t) => find.byIcon(Icons.star).evaluate().length;

void main() {
  testWidgets('별 세 번째를 누르면 3, 다시 누르면 지워진다', (t) async {
    await t.pumpWidget(_app());
    expect(_filled(t), 0);
    await t.tap(find.byIcon(Icons.star_border).at(2));
    await t.pump();
    expect(_filled(t), 3);
    await t.tap(find.byIcon(Icons.star).at(2));
    await t.pump();
    expect(_filled(t), 0);
  });

  testWidgets('감상은 500자까지만', (t) async {
    await t.pumpWidget(_app());
    await t.enterText(find.byType(TextField), 'a' * 600);
    final c = t.widget<TextField>(find.byType(TextField)).controller!;
    expect(c.text.length, 500);
  });

  testWidgets('저장하면 rating과 review가 넘어간다', (t) async {
    int? r;
    String? v;
    await t.pumpWidget(
      _app(
        onSave: ({rating, review}) async {
          r = rating;
          v = review;
        },
      ),
    );
    await t.tap(find.byIcon(Icons.star_border).at(3));
    await t.enterText(find.byType(TextField), '좋았다');
    await t.tap(find.text('저장'));
    await t.pump();
    expect((r, v), (4, '좋았다'));
  });

  testWidgets('아무것도 입력하지 않으면 null이 넘어간다', (t) async {
    var called = false;
    int? r = 9;
    String? v = 'x';
    await t.pumpWidget(
      _app(
        onSave: ({rating, review}) async {
          called = true;
          r = rating;
          v = review;
        },
      ),
    );
    await t.tap(find.text('저장'));
    await t.pump();
    expect((called, r, v), (true, null, null));
  });

  testWidgets('initialRating이 있으면 그만큼 채워져 있다', (t) async {
    await t.pumpWidget(_app(rating: 2, review: '전에 쓴 글'));
    expect(_filled(t), 2);
    expect(find.text('전에 쓴 글'), findsOneWidget);
  });

  testWidgets('건너뛰기는 onSkip, 저장 실패는 폼 안 문구', (t) async {
    var skipped = false;
    await t.pumpWidget(_app(onSkip: () => skipped = true));
    await t.tap(find.text('건너뛰기'));
    expect(skipped, true);

    await t.pumpWidget(_app(onSave: ({rating, review}) async => throw 'x'));
    await t.tap(find.text('저장'));
    await t.pump();
    expect(find.text('저장하지 못했습니다. 다시 시도해 주세요.'), findsOneWidget);
    expect(
      t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('320dp 폭에서도 별 줄이 넘치지 않는다', (t) async {
    t.view.physicalSize = const Size(320, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app());
    expect(t.takeException(), isNull);
  });
}
