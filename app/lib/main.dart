import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());
  final audio = await AudioService.init(
    builder: SessionAudio.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.sararak.sararak.session',
      androidNotificationChannelName: '독서 세션',
      // androidStopForegroundOnPause는 기본값 true로 둔다. false면 세션을 끝내도 포그라운드가 풀리지 않아 알림이 남는다.
      androidNotificationIcon: 'drawable/ic_stat_sararak',
      notificationColor: Palette.ribbon,
    ),
  );
  session.interruptionEventStream.listen(audio.interrupted);
  session.becomingNoisyEventStream.listen((_) => audio.pause());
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
    );
  }
}
