import 'dart:async';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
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
  // 이어폰 분리, 전화는 SessionAudio가 세션째 멈춘다(플레이어만 멈추면 세션은 재생 중으로 남는다)
  final _p = AudioPlayer(handleInterruptions: false);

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
  SessionAudio({
    Player? music,
    Player? ambient,
    Random? rng,
    this.retryDelay = _retryDelay,
  }) : _music = music ?? JustAudioPlayer(),
       _ambient = ambient ?? JustAudioPlayer(),
       _rng = rng ?? Random() {
    _music.processingStateStream.listen(
      (s) {
        if (s == ProcessingState.completed) _next();
      },
      // 네트워크 끊김, 잘못된 파일: 다음 곡. 불러오는 중이거나 쉬는 중에 온 오류는
      // 그 흐름이 처리하므로 넘긴다(오프라인에서 곡을 끝없이 다시 여는 것 방지)
      onError: (_) {
        if (!_loading && !(_musicRetry?.isActive ?? false)) _next();
      },
    );
    // 환경음은 반복 재생이라 끊기면 스스로 돌아오지 않는다: 잠시 뒤 다시 연다
    _ambient.processingStateStream.listen(
      (_) {},
      onError: (_) => _retryAmbient(),
    );
  }

  /// 실패 n번째에 n * retryDelay(최대 12배)만큼 쉬고 다시 연다
  final Duration Function(int fails) retryDelay;
  static Duration _retryDelay(int n) => Duration(seconds: 5 * min(n, 12));

  final Player _music, _ambient;
  final Random _rng;
  final _current = StreamController<Track?>.broadcast();
  final _musicPlaying = StreamController<bool>.broadcast();

  List<Track> _list = const [];
  int _i = 0;
  String? _book;
  Uri? _cover;
  Track? _ambientTrack;
  bool _musicOn = true, _ambientOn = true, _paused = false, _loading = false;
  Timer? _musicRetry, _ambientRetry;
  int _musicFails = 0, _ambientFails = 0;

  Stream<Track?> get currentTrack => _current.stream;
  Stream<bool> get musicPlaying => _musicPlaying.stream;

  /// [book]과 [coverUrl]은 알림에 사라락에서 읽는 책으로 보이게 하는 값.
  /// 켜짐과 멈춤은 세션마다 새로 받는다(앞 세션 값이 남지 않게, 멈춘 세션 복구는 소리 없이).
  Future<void> start(
    List<Track> playlist,
    Track? ambient, {
    String? book,
    String? coverUrl,
    bool musicOn = true,
    bool ambientOn = true,
    bool paused = false,
  }) async {
    _cancelRetries();
    _book = book;
    _cover = coverUrl == null ? null : Uri.tryParse(coverUrl);
    _list = List.of(playlist);
    _i = 0;
    _musicOn = musicOn;
    _ambientOn = ambientOn;
    _paused = paused;
    _ambientTrack = ambient;
    if (ambient != null) await _openAmbient();
    if (_list.isEmpty) {
      _current.add(null);
      // 환경음만 있어도 알림과 포그라운드 서비스가 있어야 백그라운드에서 이어진다
      if (ambient != null) {
        mediaItem.add(_item(ambient.id, ambient.title));
        await _syncMusic();
      }
      return;
    }
    await _playFrom(0);
  }

  Future<void> _openAmbient() async {
    final a = _ambientTrack;
    if (a == null) return;
    try {
      await _ambient.setUrl(a.url);
      await _ambient.setLoopMode(LoopMode.one);
      await _ambient.setVolume(0.35);
      _ambientFails = 0;
      if (_ambientOn && !_paused) await _ambient.play();
    } catch (_) {
      _retryAmbient();
    }
  }

  void _retryAmbient() {
    if (_ambientTrack == null || (_ambientRetry?.isActive ?? false)) return;
    _ambientRetry = Timer(retryDelay(++_ambientFails), _openAmbient);
  }

  void _cancelRetries() {
    _musicRetry?.cancel();
    _ambientRetry?.cancel();
    _musicFails = _ambientFails = 0;
  }

  /// i부터 차례로 시도해 처음 열리는 곡을 튼다. 모두 실패하면 음악 없이 두고 잠시 뒤 다시.
  Future<void> _playFrom(int i) async {
    _loading = true;
    try {
      for (var tries = 0; tries < _list.length; tries++) {
        _i = (i + tries) % _list.length;
        final t = _list[_i];
        try {
          await _music.setUrl(t.url);
        } catch (_) {
          continue;
        }
        _musicFails = 0;
        _current.add(t);
        mediaItem.add(_item(t.id, t.title, album: t.artist));
        await _syncMusic();
        return;
      }
    } finally {
      _loading = false;
    }
    _current.add(null);
    // 아래 await 동안 늦게 온 오류가 _next()로 한 번 더 돌지 않게 타이머를 먼저 건다
    _musicRetry?.cancel();
    if (_list.isNotEmpty) {
      final from = _i;
      _musicRetry = Timer(retryDelay(++_musicFails), () => _playFrom(from));
    }
    await _music.stop();
    _musicPlaying.add(false);
  }

  MediaItem _item(String id, String title, {String? album}) => MediaItem(
    id: id,
    title: title,
    artist: _book == null ? '사라락' : '사라락 | $_book',
    album: album,
    artUri: _cover,
  );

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
    if (_ambientTrack == null) return;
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
    if (_ambientTrack != null && _ambientOn) await _ambient.play();
    await _syncMusic();
  }

  Future<void> stopAll() async {
    _cancelRetries();
    _list = const [];
    _ambientTrack = null;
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

  /// 알림, 이어폰 버튼이 세션 일시정지와 같게 동작하도록 컨트롤러가 등록한다.
  /// 세션이 없으면 null이고 그때 오는 버튼은 무시한다(끝난 세션의 알림을 되살리지 않게).
  Future<void> Function()? onUserToggle;

  // play, pause는 방향이 있다: 이미 그 상태면 무시(블루투스 연결 때 오는 play에 세션이 멈추지 않게)
  @override
  Future<void> play() async {
    if (_paused) await onUserToggle?.call();
  }

  @override
  Future<void> pause() async {
    if (!_paused) await onUserToggle?.call();
  }

  // 알림을 쓸어 지우면 audio_service가 stop을 부른다. 세션을 끝내는 건 컨트롤러만 하므로 멈추기만 한다.
  @override
  Future<void> stop() => pause();

  bool _resumeAfterInterruption = false;

  /// 전화, 다른 앱 재생: 세션째 멈추고, 끝나면 그 때문에 멈춘 경우만 다시 튼다
  Future<void> interrupted(AudioInterruptionEvent e) async {
    if (e.type == AudioInterruptionType.duck) return; // 소리 줄이기는 OS가 한다
    if (e.begin) {
      _resumeAfterInterruption = !_paused && onUserToggle != null;
      await pause();
    } else if (_resumeAfterInterruption) {
      _resumeAfterInterruption = false;
      if (e.type == AudioInterruptionType.pause) await play();
    }
  }
}
