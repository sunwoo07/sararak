import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/core/theme.dart';

void main() {
  for (final (mode, expected) in [
    (ThemeMode.light, Palette.paper),
    (ThemeMode.dark, Palette.night),
  ]) {
    testWidgets('$mode 테마가 적용된다', (tester) async {
      late ThemeData seen;
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: mode,
          home: Builder(
            builder: (c) {
              seen = Theme.of(c);
              return const Scaffold(body: Text('사라락'));
            },
          ),
        ),
      );
      expect(seen.colorScheme.surface, expected);
      expect(seen.textTheme.displayMedium?.fontSize, 48);
    });
  }
}
