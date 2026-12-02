import 'package:flutter/services.dart';

/// 네이티브 쪽(iOS AppDelegate, Android MainActivity)과 같은 이름
const pageSoundChannel = MethodChannel('app.sararak.sararak/page_sound');

/// 탭을 바꿀 때 책장 넘기는 소리. 기다리지 않고, 실패해도 화면 동작에는 영향이 없다.
///
/// 네이티브 시스템 효과음으로 낸다(iOS AudioServicesPlaySystemSound, Android SoundPool
/// sonification). 무음 모드를 따르고 오디오 포커스를 잡지 않아 세션 음악을 멈추지 않는다.
void playPageSound() {
  pageSoundChannel.invokeMethod<void>('play').catchError((_) {});
}
