import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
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

void main() {
  test('곡 로드가 실패하면 다음 곡으로 넘어간다', () async {
    final music = FakePlayer(failUrls: {'u1'});
    final audio = SessionAudio(music: music, ambient: FakePlayer());
    final seen = <String?>[];
    audio.currentTrack.listen((t) => seen.add(t?.id));
    await audio.start([track('1', 'u1'), track('2', 'u2')], null);
    await pumpEventQueue();
    expect(seen.last, '2');
    expect(music.playing, isTrue);
  });

  test('재생 중 스트림 오류가 나면 다음 곡으로 넘어간다', () async {
    final music = FakePlayer();
    final audio = SessionAudio(
      music: music,
      ambient: FakePlayer(),
      rng: Random(1),
    );
    await audio.start([track('1', 'u1'), track('2', 'u2')], null);
    final first = music.url;
    music.fail();
    await pumpEventQueue();
    expect(music.url, isNot(first));
    expect(music.playing, isTrue);
  });

  test('음악만 끈 상태에서 resumeAll은 음악을 켜지 않는다', () async {
    final music = FakePlayer(), ambient = FakePlayer();
    final audio = SessionAudio(music: music, ambient: ambient);
    await audio.start([track('1', 'u1')], track('a', 'ua'));
    await audio.setMusicOn(false);
    await audio.pauseAll();
    expect(ambient.playing, isFalse);
    await audio.resumeAll();
    expect(music.playing, isFalse);
    expect(ambient.playing, isTrue);
  });

  test('환경음은 반복, 볼륨 0.35', () async {
    final ambient = FakePlayer();
    await SessionAudio(
      music: FakePlayer(),
      ambient: ambient,
    ).start([], track('a', 'ua'));
    expect(ambient.loop, LoopMode.one);
    expect(ambient.volume, 0.35);
    expect(ambient.playing, isTrue);
  });

  test('목록을 다 돌면 다시 섞되 직전 곡으로 시작하지 않는다', () async {
    for (var seed = 0; seed < 20; seed++) {
      final music = FakePlayer();
      final audio = SessionAudio(
        music: music,
        ambient: FakePlayer(),
        rng: Random(seed),
      );
      await audio.start([
        track('1', 'u1'),
        track('2', 'u2'),
        track('3', 'u3'),
      ], null);
      music.complete();
      await pumpEventQueue();
      music.complete();
      await pumpEventQueue();
      final last = music.url;
      music.complete();
      await pumpEventQueue();
      expect(music.url, isNot(last), reason: 'seed $seed');
    }
  });

  test('곡이 0개면 음악 플레이어를 건드리지 않는다', () async {
    final music = FakePlayer();
    await SessionAudio(music: music, ambient: FakePlayer()).start([], null);
    expect(music.url, isNull);
  });

  test('모든 곡이 실패해도 멈추지 않고 끝난다', () async {
    final music = FakePlayer(failUrls: {'u1', 'u2'});
    final audio = SessionAudio(music: music, ambient: FakePlayer());
    await audio.start([track('1', 'u1'), track('2', 'u2')], null);
    expect(music.playing, isFalse);
  });

  test('알림 버튼은 등록된 세션 일시정지 동작을 부른다', () async {
    final audio = SessionAudio(music: FakePlayer(), ambient: FakePlayer());
    var toggles = 0;
    audio.onUserToggle = () async => toggles++;
    await audio.pause();
    await audio.play();
    expect(toggles, 2);
  });

  test('플레이어 오류 스트림이 상태 스트림의 오류로 합쳐지고 같은 상태는 한 번만', () async {
    final states = StreamController<ProcessingState>();
    final errors = StreamController<Object>();
    final got = <String>[];
    withErrors(states.stream, errors.stream).listen(
      (s) => got.add(s.name),
      onError: (Object e) => got.add('error'),
    );
    states.add(ProcessingState.ready);
    states.add(ProcessingState.completed);
    states.add(ProcessingState.completed); // 위치만 바뀐 중복 이벤트
    errors.add(Exception('network'));
    await pumpEventQueue();
    // 서로 다른 스트림 사이 순서는 보장되지 않으므로 따로 본다
    expect(got.where((g) => g != 'error'), ['ready', 'completed']);
    expect(got.where((g) => g == 'error').length, 1);
  });
}
