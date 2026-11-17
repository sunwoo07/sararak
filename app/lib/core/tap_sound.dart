import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

/// 앱 전체의 버튼 효과음. 화면마다 붙이지 않고 앱 루트에서 감싼다.
///
/// 손을 뗀 자리에 버튼(Semantics button, enabled)이 있으면 한 번 재생한다.
/// [silent]가 true면(세션 화면) 내지 않는다.
class TapSound extends StatefulWidget {
  const TapSound({
    super.key,
    required this.silent,
    required this.child,
    this.play = playTapSound,
  });

  final bool Function() silent;
  final VoidCallback play;
  final Widget child;

  @override
  State<TapSound> createState() => _TapSoundState();
}

class _TapSoundState extends State<TapSound> {
  final _downs = <int, Offset>{};

  void _up(PointerUpEvent e) {
    final down = _downs.remove(e.pointer);
    if (down == null || (e.position - down).distance > kTouchSlop) return;
    if (widget.silent() || !_onButton(e.position)) return;
    widget.play();
  }

  bool _onButton(Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return false;
    final result = BoxHitTestResult();
    box.hitTest(result, position: box.globalToLocal(global));
    return result.path.any((entry) {
      final t = entry.target;
      return t is RenderSemanticsAnnotations &&
          t.properties.button == true &&
          t.properties.enabled != false;
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (e) => _downs[e.pointer] = e.position,
    onPointerCancel: (e) => _downs.remove(e.pointer),
    onPointerUp: _up,
    child: widget.child,
  );
}

AudioPlayer? _player;

/// 세션 음악과 다시 듣기를 멈추거나 줄이지 않도록 오디오 포커스를 잡지 않는다.
void playTapSound() {
  if (kIsWeb) return;
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    // iOS 앱 세션은 playback이라 just_audio로 내면 무음 스위치를 무시한다.
    // 시스템 사운드(AudioServicesPlaySystemSound)는 무음 스위치를 따르고 세션과 섞인다.
    SystemSound.play(SystemSoundType.click);
    return;
  }
  if (defaultTargetPlatform != TargetPlatform.android) return;
  final p = _player ??= _newAndroidPlayer();
  p.seek(Duration.zero).then((_) => p.play()).ignore();
}

AudioPlayer _newAndroidPlayer() {
  final p = AudioPlayer(
    handleInterruptions: false, // 다른 소리에 반응해 멈추지 않음
    handleAudioSessionActivation: false, // setActive(=오디오 포커스 요청)를 하지 않음
    androidApplyAudioAttributes: false, // 세션의 music 속성 대신 아래 속성
  );
  // ExoPlayer는 just_audio에서 handleAudioFocus=false로 쓰인다.
  // sonification은 시스템 음량을 따르고 무음과 진동 모드에서 소리가 나지 않는다.
  p.setAndroidAudioAttributes(
    const AndroidAudioAttributes(
      contentType: AndroidAudioContentType.sonification,
      usage: AndroidAudioUsage.assistanceSonification,
    ),
  );
  p.setVolume(0.5);
  p.setAsset('assets/sfx/tap.wav').ignore();
  return p;
}
