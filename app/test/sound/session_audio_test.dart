import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show LoopMode, ProcessingState;
import 'package:sararak/features/sound/session_audio.dart';

import '../fakes.dart';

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

  test('알림에는 사라락과 읽는 책, 책 표지를 보인다', () async {
    final audio = SessionAudio(music: FakePlayer(), ambient: FakePlayer());
    await audio.start(
      [track('1', 'u1')],
      null,
      book: '군주론',
      coverUrl: 'https://img.example/c.jpg',
    );
    final item = audio.mediaItem.value!;
    expect(item.artist, '사라락 | 군주론');
    expect(item.artUri, Uri.parse('https://img.example/c.jpg'));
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

  test('환경음만 끄면 resumeAll 뒤에도 꺼져 있고 음악은 계속', () async {
    final music = FakePlayer(), ambient = FakePlayer();
    final audio = SessionAudio(music: music, ambient: ambient);
    await audio.start([track('1', 'u1')], track('a', 'ua'));
    await audio.setAmbientOn(false);
    expect(ambient.playing, isFalse);
    expect(music.playing, isTrue);
    await audio.pauseAll();
    await audio.resumeAll();
    expect(ambient.playing, isFalse);
    await audio.setAmbientOn(true);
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
    withErrors(
      states.stream,
      errors.stream,
    ).listen((s) => got.add(s.name), onError: (Object e) => got.add('error'));
    states.add(ProcessingState.ready);
    states.add(ProcessingState.completed);
    states.add(ProcessingState.completed); // 위치만 바뀐 중복 이벤트
    errors.add(Exception('network'));
    await pumpEventQueue();
    // 서로 다른 스트림 사이 순서는 보장되지 않으므로 따로 본다
    expect(got.where((g) => g != 'error'), ['ready', 'completed']);
    expect(got.where((g) => g == 'error').length, 1);
  });

  test('새 세션은 앞 세션에서 꺼둔 음악과 환경음을 이어받지 않는다', () async {
    final music = FakePlayer(), ambient = FakePlayer();
    final audio = SessionAudio(music: music, ambient: ambient);
    await audio.start([track('1', 'u1')], track('a', 'ua'));
    await audio.setMusicOn(false);
    await audio.setAmbientOn(false);
    await audio.stopAll();
    await audio.start([track('1', 'u1')], track('a', 'ua'));
    expect((music.playing, ambient.playing), (true, true));
  });

  test('멈춘 세션으로 시작하면 아무 소리도 내지 않는다', () async {
    final music = FakePlayer(), ambient = FakePlayer();
    var plays = 0;
    music.onPlay = ambient.onPlay = () => plays++;
    final audio = SessionAudio(music: music, ambient: ambient);
    await audio.start([track('1', 'u1')], track('a', 'ua'), paused: true);
    expect(plays, 0);
    await audio.resumeAll();
    expect((music.playing, ambient.playing), (true, true));
  });

  test('환경음이 끊기면 잠시 뒤 다시 연다', () async {
    final ambient = FakePlayer();
    final audio = SessionAudio(
      music: FakePlayer(),
      ambient: ambient,
      retryDelay: (_) => const Duration(milliseconds: 10),
    );
    await audio.start([track('1', 'u1')], track('a', 'ua'));
    ambient.fail();
    await ambient.pause(); // 끊기면 플레이어가 멈춘다
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(ambient.loads, 2);
    expect(ambient.playing, isTrue);
  });

  test('오프라인이면 곡을 한 바퀴 시도한 뒤 쉬었다가 다시 시도한다', () async {
    final music = FakePlayer(failUrls: {'u1', 'u2'}, failEmitsError: true);
    final audio = SessionAudio(
      music: music,
      ambient: FakePlayer(),
      retryDelay: (_) => const Duration(milliseconds: 50),
    );
    await audio.start([track('1', 'u1'), track('2', 'u2')], null);
    await pumpEventQueue();
    expect(music.loads, 2);
    music.fail(); // 쉬는 중에 온 오류는 무시
    await pumpEventQueue();
    expect(music.loads, 2);
    music.failUrls.clear();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(music.playing, isTrue);
    await audio.stopAll();
  });
}
