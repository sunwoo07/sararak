import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/tap_sound.dart';
import 'core/theme.dart';
import 'features/session/session_controller.dart';
import 'features/sound/session_audio.dart';
import 'router.dart';

// fvm flutter run --dart-define-from-file=.env
const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

final supabase = Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  assert(_url != '' && _key != '', '--dart-define-from-file=.env 누락');
  await Supabase.initialize(url: _url, publishableKey: _key);
  (await AudioSession.instance).configure(
    const AudioSessionConfiguration.music(),
  );
  final audio = await AudioService.init(
    builder: SessionAudio.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.sararak.sararak.session',
      androidNotificationChannelName: '독서 세션',
      androidStopForegroundOnPause: false, // 일시정지 중에도 세션 알림 유지
      androidNotificationIcon: 'drawable/ic_stat_sararak',
      notificationColor: Palette.ribbon,
    ),
  );
  runApp(
    ProviderScope(
      overrides: [sessionAudioProvider.overrideWithValue(audio)],
      child: const SararakApp(),
    ),
  );
}

class SararakApp extends StatelessWidget {
  const SararakApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: '사라락',
      theme: lightTheme,
      darkTheme: darkTheme,
      // 뒤로 가기 툴팁, 스크린리더 안내, 복사 붙여넣기 메뉴를 한국어로
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
      builder: (_, child) => TapSound(silent: _inSession, child: child!),
    );
  }
}

/// 독서 세션 화면에서는 효과음을 내지 않는다(읽기 끝내기 화면은 제외)
bool _inSession() {
  final at = router.state.matchedLocation;
  return at.startsWith('/session/') && at != '/session/end';
}
