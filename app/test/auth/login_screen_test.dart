import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/features/auth/login_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthRetryableFetchException;

void main() {
  testWidgets('로그인 화면은 이메일 폼만 있고 소셜 버튼이 없다', (t) async {
    final semantics = t.ensureSemantics();
    await t.pumpWidget(const MaterialApp(home: LoginScreen()));

    expect(find.widgetWithText(TextField, '이메일'), findsOneWidget);
    expect(find.widgetWithText(TextField, '비밀번호'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '로그인'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);

    await t.tap(find.widgetWithText(Tab, '가입'));
    await t.pumpAndSettle();
    await t.pump();
    expect(find.bySemanticsLabel('처음 오셨군요'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '계정 만들기'), findsOneWidget);
    expect(find.text('6자 이상'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('빈 칸과 잘못된 형식은 서버에 보내기 전에 막는다', (t) async {
    await t.pumpWidget(const MaterialApp(home: LoginScreen()));
    await t.tap(find.widgetWithText(Tab, '가입'));
    await t.pumpAndSettle();
    await t.pump();

    await t.tap(find.widgetWithText(FilledButton, '계정 만들기'));
    await t.pump();
    expect(find.text('이메일을 입력해 주세요.'), findsOneWidget);
    expect(find.text('비밀번호를 입력해 주세요.'), findsOneWidget);

    await t.enterText(find.widgetWithText(TextField, '이메일'), 'abc');
    await t.enterText(find.widgetWithText(TextField, '비밀번호'), '12');
    await t.tap(find.widgetWithText(FilledButton, '계정 만들기'));
    await t.pump();
    expect(find.text('이메일 형식이 맞지 않습니다.'), findsOneWidget);
    expect(find.text('6자 이상으로 정해 주세요.'), findsOneWidget);
  });

  testWidgets('비밀번호 보기 버튼으로 가림을 바꾼다', (t) async {
    await t.pumpWidget(const MaterialApp(home: LoginScreen()));
    bool obscured() => t
        .widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextField, '비밀번호'),
            matching: find.byType(EditableText),
          ),
        )
        .obscureText;
    expect(obscured(), isTrue);
    await t.tap(find.byTooltip('비밀번호 보기'));
    await t.pump();
    expect(obscured(), isFalse);
  });

  testWidgets('인증 코드 화면은 자리 수를 확인하고 폼으로 돌아갈 수 있다', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: LoginScreen(verifying: 'a@example.com')),
    );
    expect(find.widgetWithText(TextField, '인증 코드'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '인증하기'), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);

    await t.enterText(find.widgetWithText(TextField, '인증 코드'), '123');
    await t.tap(find.widgetWithText(FilledButton, '인증하기'));
    await t.pump();
    expect(find.text('메일에 적힌 $otpLength자리 숫자를 넣어 주세요.'), findsOneWidget);

    await t.tap(find.text('다른 이메일로'));
    await t.pump();
    expect(find.byType(TabBar), findsOneWidget);
    expect(find.widgetWithText(TextField, '인증 코드'), findsNothing);
  });

  test('서버 오류는 한국어로 바꾸고 모르는 코드도 영어를 내보내지 않는다', () {
    String m(String? code) =>
        authMessage(AuthException('English message', code: code));
    expect(m('invalid_credentials'), '이메일이나 비밀번호가 맞지 않습니다.');
    expect(m('email_not_confirmed'), contains('이메일 인증'));
    expect(m('over_email_send_rate_limit'), contains('잠시 후'));
    expect(m('otp_expired'), contains('코드'));
    expect(m('something_new'), isNot(contains('English')));
    expect(m(null), isNot(contains('English')));
    // 연결 실패는 코드 없이 오는 AuthException 하위 형이다
    expect(authMessage(AuthRetryableFetchException()), contains('네트워크'));
  });

  testWidgets('코드 화면에서 뒤로 가기는 앱을 닫지 않고 폼으로 돌아간다', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: LoginScreen(verifying: 'a@b.co')),
    );
    expect(find.widgetWithText(TextField, '인증 코드'), findsOneWidget);
    final handled = await t.binding.handlePopRoute();
    await t.pump();
    expect(handled, isTrue);
    expect(find.byType(TabBar), findsOneWidget);
  });

  testWidgets('폼을 좌우로 밀어 로그인과 가입을 바꾼다', (t) async {
    await t.pumpWidget(const MaterialApp(home: LoginScreen()));
    final form = find.bySemanticsLabel('사라락');
    expect(find.text('계정 만들기'), findsNothing);
    await t.fling(form, const Offset(-300, 0), 1000);
    await t.pumpAndSettle();
    expect(find.text('계정 만들기'), findsOneWidget);
    await t.fling(form, const Offset(300, 0), 1000);
    await t.pumpAndSettle();
    expect(find.text('계정 만들기'), findsNothing);
  });
}
