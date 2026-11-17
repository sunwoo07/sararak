import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../session/session_controller.dart';
import '../session/session_repository.dart';
import 'session_audio.dart';
import 'sound_types.dart';

/// 지금 다시 듣는 세션. track이 null이면 불러오는 중.
class ReplayState {
  const ReplayState({required this.sessionId, this.track});
  final String sessionId;
  final Track? track;
}

/// SessionAudio(audio_service)와 섞지 않는 별도 플레이어 두 개
final replayPlayersProvider = Provider<({Player music, Player ambient})>(
  (ref) => (music: JustAudioPlayer(), ambient: JustAudioPlayer()),
);

final replayProvider = NotifierProvider<ReplayController, ReplayState?>(
  ReplayController.new,
);

/// 지난 세션의 곡을 목록 순서로 한 번씩 틀고, 환경음을 곁들인다. 동시에 하나만.
class ReplayController extends Notifier<ReplayState?> {
  // stop()마다 올린다. 기다리는 사이 값이 바뀌었으면 그 재생은 버린다.
  int _gen = 0;
  List<Track> _list = const [];
  int _i = 0;

  ({Player music, Player ambient}) get _players =>
      ref.read(replayPlayersProvider);

  @override
  ReplayState? build() {
    ref.listen(sessionControllerProvider, (_, next) {
      if (next != null) stop();
    });
    final sub = _players.music.processingStateStream.listen(
      (s) {
        if (s == ProcessingState.completed) _next();
      },
      onError: (_) => _next(), // 네트워크 끊김, 잘못된 파일: 다음 곡
    );
    ref.onDispose(sub.cancel);
    return null;
  }

  Future<void> toggle(PastSession s) async {
    if (ref.read(sessionControllerProvider) != null) return;
    final same = state?.sessionId == s.id;
    final stopped = stop(); // 앞부분은 동기로 돌아 _gen이 바로 오른다
    if (same) return stopped;
    final gen = _gen;
    state = ReplayState(sessionId: s.id);
    await stopped;
    final ({List<Track> music, Track? ambient}) r;
    try {
      r = await ref.read(sessionRepositoryProvider).replayOf(s);
    } catch (_) {
      if (gen == _gen) await stop();
      return;
    }
    if (gen != _gen) return;
    _list = r.music;
    final ambient = r.ambient;
    if (ambient != null) {
      final p = _players.ambient;
      try {
        await p.setUrl(ambient.url);
        await p.setLoopMode(LoopMode.one);
        await p.setVolume(0.35);
        if (gen != _gen) return;
        await p.play();
      } catch (_) {
        // 환경음 없이 계속
      }
    }
    if (gen == _gen) await _playFrom(0, gen);
  }

  void _next() {
    if (state?.track != null) _playFrom(_i + 1, _gen);
  }

  /// i부터 처음 열리는 곡을 튼다. 더 없으면 환경음까지 멈춘다.
  Future<void> _playFrom(int i, int gen) async {
    final music = _players.music;
    // 불러오는 동안 track을 비워 _next가 로드 실패 오류로 한 번 더 넘기지 않게 한다
    state = ReplayState(sessionId: state!.sessionId);
    for (; i < _list.length; i++) {
      try {
        await music.setUrl(_list[i].url);
      } catch (_) {
        if (gen != _gen) return;
        continue;
      }
      if (gen != _gen) return;
      _i = i;
      state = ReplayState(sessionId: state!.sessionId, track: _list[i]);
      await music.play();
      return;
    }
    if (gen == _gen) await stop();
  }

  Future<void> stop() async {
    if (!ref.mounted) return; // 앱 전체가 내려가는 중 (버튼 dispose 뒤에 불린 경우)
    _gen++;
    _list = const [];
    state = null;
    await Future.wait([_players.music.stop(), _players.ambient.stop()]);
  }
}
