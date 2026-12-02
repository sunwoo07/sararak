import 'dart:async';

import 'package:just_audio/just_audio.dart' show LoopMode, ProcessingState;
import 'package:sararak/features/sound/session_audio.dart';
import 'package:sararak/features/sound/sound_types.dart';

class FakePlayer implements Player {
  FakePlayer({this.failUrls = const {}, this.failEmitsError = false});

  final Set<String> failUrls;

  /// 실제 AudioPlayer처럼 로드 실패가 상태 스트림 오류로도 온다
  final bool failEmitsError;
  final _states = StreamController<ProcessingState>.broadcast();
  String? url;
  bool playing = false;
  LoopMode? loop;
  double volume = 1;

  @override
  Future<void> setUrl(String u) async {
    loads++;
    if (failUrls.contains(u)) {
      if (failEmitsError) fail();
      throw Exception('load failed: $u');
    }
    url = u;
  }

  void Function()? onPlay;
  int loads = 0;

  @override
  Future<void> play() async {
    onPlay?.call();
    playing = true;
  }

  @override
  Future<void> pause() async => playing = false;
  @override
  Future<void> stop() async => playing = false;
  @override
  Future<void> setVolume(double v) async => volume = v;
  @override
  Future<void> setLoopMode(LoopMode m) async => loop = m;
  @override
  Stream<ProcessingState> get processingStateStream => _states.stream;

  void complete() => _states.add(ProcessingState.completed);
  void fail() => _states.addError(Exception('stream dropped'));
}

Track track(String id, String url) =>
    Track(id: id, kind: 'music', title: id, url: url, moods: const []);
