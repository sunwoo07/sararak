import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../main.dart';
import '../home/sararak_logo.dart';

/// 이메일 인증 후 앱으로 돌아오는 딥링크. 대시보드 Redirect URLs에도 등록해야 한다.
const _callback = 'app.sararak.sararak://login-callback';
String? get _redirect => kIsWeb ? null : _callback;

/// 서버의 비밀번호 최소 길이(대시보드 Authentication 설정)와 맞춘다.
const minPasswordLength = 6;

/// 인증 메일의 코드 길이. 대시보드 Authentication의 Email OTP Length와 맞춘다.
const otpLength = 8;

const _networkMessage = '네트워크 오류가 발생했습니다. 잠시 후 다시 시도해 주세요.';

/// 서버 오류 코드를 사용자에게 보일 문장으로. 서버 메시지는 영어라 그대로 쓰지 않는다.
/// 연결 실패도 AuthException(AuthRetryableFetchException)으로 오므로 먼저 가른다.
String authMessage(AuthException e) => e is AuthRetryableFetchException
    ? _networkMessage
    : switch (e.code) {
        'invalid_credentials' => '이메일이나 비밀번호가 맞지 않습니다.',
        'email_not_confirmed' => '아직 이메일 인증을 하지 않았습니다. 메일함을 확인해 주세요.',
        'user_already_exists' => '이미 가입된 이메일입니다. 로그인해 주세요.',
        'otp_expired' => '코드가 맞지 않거나 시간이 지났습니다. 메일을 다시 받아 주세요.',
        'weak_password' => '비밀번호는 $minPasswordLength자 이상으로 정해 주세요.',
        'validation_failed' || 'email_address_invalid' => '이메일 주소를 다시 확인해 주세요.',
        'over_email_send_rate_limit' ||
        'over_request_rate_limit' => '요청이 많습니다. 잠시 후 다시 시도해 주세요.',
        _ => '로그인하지 못했습니다. 잠시 후 다시 시도해 주세요.',
      };

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.verifying});

  /// 코드 입력 화면부터 열 때의 이메일. 테스트용.
  @visibleForTesting
  final String? verifying;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  /// 0 로그인, 1 가입. 탭을 누르거나 밀어도 같은 모드 전환을 거친다.
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(() {
      if (!_tabs.indexIsChanging && (_tabs.index == 1) != _signUp) _setMode();
    });
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  bool _showPassword = false;
  String? _emailError, _passwordError, _codeError;

  /// 인증 메일을 보낸 주소. 있으면 폼 대신 코드 입력 화면을 보여준다.
  late String? _sentTo = widget.verifying;

  /// 인증 전 계정으로 로그인해 코드 화면에 왔다. 이때는 메일을 새로 보내지 않았다.
  bool _fromLogin = false;

  @override
  void dispose() {
    _tabs.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void _show(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  /// 서버에 보내기 전에 빈 칸과 형식을 확인한다. 통과하면 true.
  bool _validate() {
    final email = _email.text.trim();
    final password = _password.text;
    setState(() {
      _emailError = email.isEmpty
          ? '이메일을 입력해 주세요.'
          : RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
          ? null
          : '이메일 형식이 맞지 않습니다.';
      _passwordError = password.isEmpty
          ? '비밀번호를 입력해 주세요.'
          : _signUp && password.length < minPasswordLength
          ? '$minPasswordLength자 이상으로 정해 주세요.'
          : null;
    });
    return _emailError == null && _passwordError == null;
  }

  Future<void> _submit() async {
    if (_busy || !_validate()) return;
    final email = _email.text.trim();
    final password = _password.text;
    setState(() => _busy = true);
    try {
      if (!_signUp) {
        await supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );
        return;
      }
      final res = await supabase.auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: _redirect,
      );
      if (res.session != null) return; // 이메일 인증이 꺼져 있으면 바로 로그인된다
      // 이미 가입된 주소면 서버가 오류 대신 빈 identities를 돌려준다(가입 여부 노출 방지)
      if (res.user?.identities?.isEmpty ?? false) {
        _toLogin();
        _show('이미 가입된 이메일입니다. 로그인해 주세요.');
        return;
      }
      _toLogin();
      setState(() => _sentTo = email);
    } on AuthException catch (e) {
      if (e.code == 'email_not_confirmed') {
        setState(() {
          _sentTo = email;
          _fromLogin = true;
        });
      }
      _show(authMessage(e));
    } catch (_) {
      _show(_networkMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 메일의 코드로 인증한다. 링크를 다른 기기에서 열었거나 앱이 없는 기기에서 메일을 본 경우를 위한 길.
  Future<void> _verify() async {
    final email = _sentTo;
    final code = _code.text.trim();
    if (_busy || email == null) return;
    if (!RegExp('^\\d{$otpLength}\$').hasMatch(code)) {
      setState(() => _codeError = '메일에 적힌 $otpLength자리 숫자를 넣어 주세요.');
      return;
    }
    setState(() => _busy = true);
    try {
      // 성공하면 세션이 생기고 라우터가 홈으로 보낸다
      await supabase.auth.verifyOTP(
        type: OtpType.email,
        email: email,
        token: code,
      );
    } on AuthException catch (e) {
      _show(authMessage(e));
    } catch (_) {
      _show(_networkMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 코드 입력 화면을 닫고 폼으로 돌아간다(다른 이메일로 가입하거나 로그인할 때).
  void _back() => setState(() {
    _sentTo = null;
    _fromLogin = false;
    _code.clear();
    _codeError = null;
  });

  Future<void> _resend() async {
    final email = _sentTo;
    if (_busy || email == null) return;
    setState(() => _busy = true);
    try {
      await supabase.auth.resend(
        type: OtpType.signup,
        email: email,
        emailRedirectTo: _redirect,
      );
      if (mounted) setState(() => _fromLogin = false);
      _show('인증 메일을 다시 보냈습니다. 이전 메일의 코드는 더 이상 쓸 수 없어요.');
    } on AuthException catch (e) {
      _show(authMessage(e));
    } catch (_) {
      _show(_networkMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 가입을 마치면 로그인 모드로 돌아간다. 이메일은 남기고 비밀번호는 지운다.
  void _toLogin() {
    _tabs.index = 0;
    setState(() {
      _signUp = false;
      _password.clear();
      _passwordError = null;
    });
  }

  void _setMode() => setState(() {
    _signUp = _tabs.index == 1;
    _emailError = _passwordError = null;
  });

  List<Widget> _verifyView(String email, TextTheme text) => [
    _KeepAll('메일을 확인해 주세요', style: text.headlineSmall),
    const SizedBox(height: 8),
    _KeepAll(
      _fromLogin
          ? '$email 은 아직 인증 전이에요. 가입할 때 받은 메일의 $otpLength자리 코드를 넣거나, 이 휴대폰에서 메일의 버튼을 누르면 시작해요. 메일이 없으면 아래 메일 다시 보내기를 눌러 주세요.'
          : '$email 으로 인증 메일을 보냈어요. 메일에 적힌 $otpLength자리 코드를 넣거나, 이 휴대폰에서 메일의 버튼을 누르면 시작해요.',
      style: text.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
    const SizedBox(height: 24),
    TextField(
      controller: _code,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      maxLength: otpLength,
      autofillHints: const [AutofillHints.oneTimeCode],
      onChanged: (_) {
        if (_codeError != null) setState(() => _codeError = null);
      },
      onSubmitted: (_) => _verify(),
      decoration: InputDecoration(
        labelText: '인증 코드',
        counterText: '',
        errorText: _codeError,
        helperText: '메일이 안 보이면 스팸함도 확인해 주세요. 여러 통이면 가장 최근 메일의 코드만 쓸 수 있어요.',
        helperMaxLines: 3,
        errorMaxLines: 3,
      ),
    ),
    const SizedBox(height: 16),
    FilledButton(onPressed: _busy ? null : _verify, child: const Text('인증하기')),
    const SizedBox(height: 8),
    Wrap(
      alignment: WrapAlignment.spaceBetween,
      children: [
        TextButton(
          onPressed: _busy ? null : _back,
          child: const Text('다른 이메일로'),
        ),
        TextButton(
          onPressed: _busy ? null : _resend,
          child: const Text('메일 다시 보내기'),
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final sentTo = _sentTo;
    // 코드 화면에서 Android 뒤로 가기는 앱을 닫지 않고 폼으로 돌아간다
    return PopScope(
      canPop: sentTo == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _back();
      },
      child: Scaffold(
        body: SafeArea(
          // 폼을 좌우로 밀어도 로그인과 가입이 바뀐다(왼쪽으로 밀면 가입)
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: sentTo != null || _busy
                ? null
                : (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v != 0) _tabs.animateTo(v < 0 ? 1 : 0);
                  },
            child: AutofillGroup(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: SararakLogo(),
                  ),
                  const SizedBox(height: 32),
                  if (sentTo != null)
                    ..._verifyView(sentTo, text)
                  else ...[
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.5,
                      child: TabBar(
                        controller: _tabs,
                        enableFeedback: false,
                        tabs: const [
                          Tab(text: '로그인'),
                          Tab(text: '가입'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topLeft,
                        children: [...previous, ?current],
                      ),
                      child: Column(
                        key: ValueKey(_signUp),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _KeepAll(
                            _signUp ? '처음 오셨군요' : '다시 만나서 반가워요',
                            style: text.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          _KeepAll(
                            _signUp
                                ? '계정을 만들고 메일의 링크를 누르면 바로 시작해요.'
                                : '읽던 책과 그때의 소리가 그대로 기다리고 있어요.',
                            style: text.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      // enableSuggestions: false는 Android에서 입력 타입에 비밀번호 변형을 섞어 일부 키보드가 숫자 키패드를 띄운다.
                      autofillHints: const [AutofillHints.email],
                      onChanged: (_) {
                        if (_emailError != null) {
                          setState(() => _emailError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: '이메일',
                        errorText: _emailError,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _password,
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.done,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: [
                        _signUp
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      onChanged: (_) {
                        if (_passwordError != null) {
                          setState(() => _passwordError = null);
                        }
                      },
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: '비밀번호',
                        helperText: _signUp ? '$minPasswordLength자 이상' : null,
                        errorText: _passwordError,
                        suffixIcon: IconButton(
                          tooltip: _showPassword ? '비밀번호 숨기기' : '비밀번호 보기',
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: Text(_signUp ? '계정 만들기' : '로그인'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 한국어를 글자가 아니라 띄어쓰기 단위로 줄바꿈한다(큰 글꼴에서 "오셨군 / 요"를 막는다).
class _KeepAll extends StatelessWidget {
  const _KeepAll(this.text, {this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: text,
    excludeSemantics: true,
    child: Wrap(
      children: [for (final w in text.split(' ')) Text('$w ', style: style)],
    ),
  );
}
