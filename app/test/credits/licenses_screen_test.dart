import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/features/credits/licenses_screen.dart';

void main() {
  test('패키지별로 묶고 이름 순', () async {
    LicenseRegistry.reset();
    LicenseRegistry.addLicense(
      () => Stream.fromIterable([
        const LicenseEntryWithLineBreaks(['zeta', 'alpha'], 'MIT text'),
        const LicenseEntryWithLineBreaks(['alpha'], 'BSD text'),
      ]),
    );
    final m = await loadLicenses();
    expect(m.keys, ['alpha', 'zeta']);
    expect(m['alpha']!.length, 2);
    LicenseRegistry.reset();
  });

  testWidgets('목록에서 패키지를 누르면 본문', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: LicensesScreen(
          load: () async => {
            'alpha': [
              const LicenseEntryWithLineBreaks([
                'alpha',
              ], 'Permission is granted'),
            ],
          },
        ),
      ),
    );
    await t.pump();
    expect(find.text('오픈소스 라이선스'), findsOneWidget);
    expect(find.text('라이선스 1개'), findsOneWidget);
    expect(find.textContaining('Powered by'), findsNothing);
    await t.tap(find.text('alpha'));
    await t.pumpAndSettle();
    expect(find.text('Permission is granted'), findsOneWidget);
  });
}
