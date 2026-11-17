import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/core/tap_sound.dart';

void main() {
  Future<int Function()> pump(WidgetTester t, {bool silent = false}) async {
    var plays = 0;
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) =>
            TapSound(silent: () => silent, play: () => plays++, child: child!),
        home: Scaffold(
          body: Column(
            children: [
              FilledButton(onPressed: () {}, child: const Text('버튼')),
              const FilledButton(onPressed: null, child: Text('꺼짐')),
              const Text('글자'),
            ],
          ),
        ),
      ),
    );
    return () => plays;
  }

  testWidgets('버튼 탭에 한 번 재생', (t) async {
    final plays = await pump(t);
    await t.tap(find.text('버튼'));
    expect(plays(), 1);
  });

  testWidgets('버튼이 아니거나 꺼진 버튼이면 재생 안 함', (t) async {
    final plays = await pump(t);
    await t.tap(find.text('글자'));
    await t.tap(find.text('꺼짐'), warnIfMissed: false);
    expect(plays(), 0);
  });

  testWidgets('끌기는 탭이 아니다', (t) async {
    final plays = await pump(t);
    await t.drag(find.text('버튼'), const Offset(0, 80));
    expect(plays(), 0);
  });

  testWidgets('세션 화면에서는 재생 안 함', (t) async {
    final plays = await pump(t, silent: true);
    await t.tap(find.text('버튼'));
    expect(plays(), 0);
  });
}
