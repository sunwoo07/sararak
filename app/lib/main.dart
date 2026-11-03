import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// fvm flutter run --dart-define-from-file=.env
const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

final supabase = Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  assert(_url != '' && _key != '', '--dart-define-from-file=.env 누락');
  await Supabase.initialize(url: _url, publishableKey: _key);
  // ponytail: 익명 로그인으로 시작. 계정 유지가 필요해지면 updateUser로 이메일 연결.
  if (supabase.auth.currentSession == null) {
    await supabase.auth.signInAnonymously();
  }
  runApp(const SararakApp());
}

class SararakApp extends StatelessWidget {
  const SararakApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '사라락',
      home: Scaffold(
        body: Center(child: Text('user: ${supabase.auth.currentUser?.id}')),
      ),
    );
  }
}
