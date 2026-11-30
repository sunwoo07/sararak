import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/features/auth/login_screen.dart';

void main() {
  testWidgets('로그인 화면은 이메일 폼만 있고 소셜 버튼이 없다', (t) async {
    await t.pumpWidget(const MaterialApp(home: LoginScreen()));

    expect(find.widgetWithText(TextField, '이메일'), findsOneWidget);
    expect(find.widgetWithText(TextField, '비밀번호'), findsOneWidget);
    expect(find.text('이메일로 로그인'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(Divider), findsNothing);
    expect(find.textContaining('계속하기'), findsNothing);

    await t.tap(find.text('이메일로 가입하기'));
    await t.pump();
    expect(find.text('이메일로 가입'), findsOneWidget);
  });
}
