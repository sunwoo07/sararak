import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'router.dart';

// fvm flutter run --dart-define-from-file=.env
const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

final supabase = Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  assert(_url != '' && _key != '', '--dart-define-from-file=.env 누락');
  await Supabase.initialize(url: _url, publishableKey: _key);
  runApp(const SararakApp());
}

class SararakApp extends StatelessWidget {
  const SararakApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(title: '사라락', routerConfig: router);
  }
}
