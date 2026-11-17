import 'dart:async';

import 'package:just_audio/just_audio.dart' show LoopMode, ProcessingState;
import 'package:sararak/features/sound/session_audio.dart';
import 'package:sararak/features/sound/sound_types.dart';

class FakePlayer implements Player {
  FakePlayer({this.failUrls = const {}});

  final Set<String> failUrls;
  final _states = StreamController<ProcessingState>.broadcast();
  String? url;
  bool playing = false;
  LoopMode? loop;
  double volume = 1;

  @override
  Future<void> setUrl(String u) async {
    if (failUrls.contains(u)) throw Exception('load failed: $u');
    url = u;
  }

  @override
  Future<void> play() async => playing = true;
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
