import 'dart:async';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import 'sound_types.dart';

/// SessionAudio가 쓰는 플레이어 기능만. 테스트에서 가짜로 바꿔 끼운다.
abstract class Player {
  Future<void> setUrl(String url);
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> setVolume(double v);
  Future<void> setLoopMode(LoopMode m);

  /// 재생 오류는 스트림 오류로 온다
  Stream<ProcessingState> get processingStateStream;
}

class JustAudioPlayer implements Player {
  final _p = AudioPlayer();

  @override
  Future<void> setUrl(String url) => _p.setUrl(url);
  // just_audio의 play()는 재생이 멈출 때 끝나므로 기다리지 않는다
  @override
  Future<void> play() async => unawaited(_p.play());
  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> stop() => _p.stop();
  @override
  Future<void> setVolume(double v) => _p.setVolume(v);
  @override
  Future<void> setLoopMode(LoopMode m) => _p.setLoopMode(m);
  @override
  Stream<ProcessingState> get processingStateStream => withErrors(
    _p.playbackEventStream.map((e) => e.processingState),
    _p.errorStream,
  );
}

/// just_audio 0.10은 재생 오류를 playbackEventStream이 아니라 errorStream으로만 보낸다.
/// 오류를 상태 스트림의 오류로 합치고, 위치만 바뀐 같은 상태 이벤트는 거른다
/// (completed가 두 번 오면 곡을 건너뛴다).
Stream<ProcessingState> withErrors(
  Stream<ProcessingState> states,
  Stream<Object> errors,
) {
  late final StreamController<ProcessingState> out;
  final subs = <StreamSubscription<Object?>>[];
  out = StreamController<ProcessingState>.broadcast(
    onListen: () {
      subs
        ..add(states.distinct().listen(out.add, onError: out.addError))
        ..add(errors.listen(out.addError));
    },
    onCancel: () {
      for (final s in subs) {
        s.cancel();
      }
      subs.clear();
    },
  );
  return out.stream;
}

/// 음악 목록(차례로, 다 돌면 다시 섞음) + 환경음 1개(반복).
/// audio_service 핸들러라 화면이 꺼져도 재생되고 알림에서 멈출 수 있다.
class SessionAudio extends BaseAudioHandler {
  SessionAudio({Player? music, Player? ambient, Random? rng})
    : _music = music ?? JustAudioPlayer(),
      _ambient = ambient ?? JustAudioPlayer(),
      _rng = rng ?? Random() {
    _music.processingStateStream.listen(
      (s) {
        if (s == ProcessingState.completed) _next();
      },
      onError: (_) => _next(), // 네트워크 끊김, 잘못된 파일: 다음 곡
    );
  }

  final Player _music, _ambient;
  final Random _rng;
  final _current = StreamController<Track?>.broadcast();
  final _musicPlaying = StreamController<bool>.broadcast();

  List<Track> _list = const [];
  int _i = 0;
  bool _musicOn = true, _ambientOn = true, _paused = false, _hasAmbient = false;

  Stream<Track?> get currentTrack => _current.stream;
  Stream<bool> get musicPlaying => _musicPlaying.stream;

  Future<void> start(List<Track> playlist, Track? ambient) async {
    _list = List.of(playlist);
    _i = 0;
    _paused = false;
    _hasAmbient = ambient != null;
    if (ambient != null) {
      try {
        await _ambient.setUrl(ambient.url);
        await _ambient.setLoopMode(LoopMode.one);
        await _ambient.setVolume(0.35);
        if (_ambientOn) await _ambient.play();
      } catch (_) {
        _hasAmbient = false; // 환경음 없이 계속
      }
    }
    if (_list.isEmpty) {
      _current.add(null);
      return;
    }
    await _playFrom(0);
  }

  /// i부터 차례로 시도해 처음 열리는 곡을 튼다. 모두 실패하면 음악 없이 둔다.
  Future<void> _playFrom(int i) async {
    for (var tries = 0; tries < _list.length; tries++) {
      _i = (i + tries) % _list.length;
      final t = _list[_i];
      try {
        await _music.setUrl(t.url);
      } catch (_) {
        continue;
      }
      _current.add(t);
      mediaItem.add(MediaItem(id: t.id, title: t.title, artist: t.artist));
      await _syncMusic();
      return;
    }
    _current.add(null);
    await _music.stop();
    _musicPlaying.add(false);
  }

  Future<void> _next() async {
    if (_list.isEmpty) return;
    if (_i + 1 < _list.length) return _playFrom(_i + 1);
    final last = _list[_i];
    _list.shuffle(_rng);
    if (_list.length > 1 && _list.first.id == last.id) {
      _list.add(_list.removeAt(0)); // 직전 곡으로 다시 시작하지 않는다
    }
    await _playFrom(0);
  }

  Future<void> _syncMusic() async {
    final on = _musicOn && !_paused && _list.isNotEmpty;
    on ? await _music.play() : await _music.pause();
    _musicPlaying.add(on);
    playbackState.add(
      playbackState.value.copyWith(
        playing: !_paused,
        controls: [_paused ? MediaControl.play : MediaControl.pause],
        processingState: AudioProcessingState.ready,
      ),
    );
  }

  /// 음악만 켜고 끈다. 세션 시간과 환경음은 그대로.
  Future<void> setMusicOn(bool on) async {
    _musicOn = on;
    await _syncMusic();
  }

  /// 환경음만 켜고 끈다. 세션 시간과 음악은 그대로.
  Future<void> setAmbientOn(bool on) async {
    _ambientOn = on;
    if (!_hasAmbient) return;
    on && !_paused ? await _ambient.play() : await _ambient.pause();
  }

  /// 세션 일시정지: 음악과 환경음 모두
  Future<void> pauseAll() async {
    _paused = true;
    await _ambient.pause();
    await _syncMusic();
  }

  /// 음악이나 환경음을 꺼둔 상태였다면 꺼진 채로 둔다
  Future<void> resumeAll() async {
    _paused = false;
    if (_hasAmbient && _ambientOn) await _ambient.play();
    await _syncMusic();
  }

  Future<void> stopAll() async {
    _list = const [];
    await _music.stop();
    await _ambient.stop();
    _current.add(null);
    _musicPlaying.add(false);
    playbackState.add(
      playbackState.value.copyWith(
        playing: false,
        processingState: AudioProcessingState.idle,
      ),
    );
  }

  /// 알림, 이어폰 버튼이 세션 일시정지와 같게 동작하도록 컨트롤러가 등록한다
  Future<void> Function()? onUserToggle;

  @override
  Future<void> play() => onUserToggle?.call() ?? resumeAll();
  @override
  Future<void> pause() => onUserToggle?.call() ?? pauseAll();
  @override
  Future<void> stop() => stopAll();
}
