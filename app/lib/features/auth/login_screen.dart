import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../main.dart';

/// OAuth와 이메일 인증 후 앱으로 돌아오는 딥링크. 대시보드 Redirect URLs에도 등록해야 한다.
const _callback = 'app.sararak.sararak://login-callback';
String? get _redirect => kIsWeb ? null : _callback;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on AuthException catch (e) {
      _show(e.message);
    } catch (_) {
      _show('네트워크 오류가 발생했습니다. 잠시 후 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _show(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submitEmail() => _run(() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (!_signUp) {
      await supabase.auth.signInWithPassword(email: email, password: password);
      return;
    }
    final res = await supabase.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: _redirect,
    );
    // 이메일 인증을 켜 두면 세션 없이 돌아온다
    if (res.session == null) _show('인증 메일을 보냈습니다. 메일의 링크를 눌러 주세요.');
  });

  Future<void> _social(OAuthProvider provider) => _run(() async {
    await supabase.auth.signInWithOAuth(
      provider,
      redirectTo: _redirect,
      authScreenLaunchMode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
    );
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 48),
            Text('사라락', style: Theme.of(context).textTheme.headlineLarge),
            const SizedBox(height: 32),
            OutlinedButton(
              onPressed: _busy ? null : () => _social(OAuthProvider.google),
              child: const Text('Google로 계속하기'),
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => _social(OAuthProvider.kakao),
              child: const Text('카카오로 계속하기'),
            ),
            OutlinedButton(
              // Supabase 기본 제공이 아니라 대시보드에 custom provider로 등록
              onPressed: _busy
                  ? null
                  : () => _social(OAuthProvider('custom:naver')),
              child: const Text('네이버로 계속하기'),
            ),
            const Divider(height: 48),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: '이메일'),
            ),
            TextField(
              controller: _password,
              obscureText: true,
              autofillHints: [
                _signUp ? AutofillHints.newPassword : AutofillHints.password,
              ],
              decoration: const InputDecoration(labelText: '비밀번호'),
              onSubmitted: (_) => _busy ? null : _submitEmail(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _submitEmail,
              child: Text(_signUp ? '이메일로 가입' : '이메일로 로그인'),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() => _signUp = !_signUp),
              child: Text(_signUp ? '이미 계정이 있어요' : '이메일로 가입하기'),
            ),
          ],
        ),
      ),
    );
  }
}
