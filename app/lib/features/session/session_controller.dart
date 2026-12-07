import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../library/book_repository.dart';
import '../sound/location_weather.dart';
import '../sound/matching.dart';
import '../sound/session_audio.dart';
import '../sound/sound_types.dart';
import 'end_input.dart';
import 'resume.dart';
import 'session_clock.dart';
import 'session_local.dart';
import 'session_repository.dart';

/// main()에서 AudioService.init 결과로 override한다
final sessionAudioProvider = Provider<SessionAudio>(
  (ref) => throw UnimplementedError('main에서 override'),
);
final sessionRepositoryProvider = Provider((ref) => const SessionRepository());

class SessionState {
  const SessionState({
    required this.row,
    required this.book,
    this.track,
    this.ambientTitle,
    this.musicOn = true,
    this.ambientOn = true,
    this.hasMusic = true,
  });

  final SessionRow row;
  final MyBook book;
  final Track? track;
  final String? ambientTitle;
  final bool musicOn, ambientOn, hasMusic;
  bool get paused => row.pausedAt != null;

  SessionState copyWith({
    SessionRow? row,
    Track? track,
    bool? musicOn,
    bool? ambientOn,
    bool clearTrack = false,
  }) => SessionState(
    row: row ?? this.row,
    book: book,
    track: clearTrack ? null : track ?? this.track,
    ambientTitle: ambientTitle,
    musicOn: musicOn ?? this.musicOn,
    ambientOn: ambientOn ?? this.ambientOn,
    hasMusic: hasMusic,
  );
}

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionState?>(SessionController.new);

class SessionController extends Notifier<SessionState?> {
  final _rng = Random();
  StreamSubscription<Track?>? _sub;
  int _position = 0;

  SessionAudio get _audio => ref.read(sessionAudioProvider);
  SessionRepository get _repo => ref.read(sessionRepositoryProvider);
  SessionLocalStore get _store => ref.read(sessionLocalProvider);
  WeatherCache get _weather => ref.read(weatherCacheProvider);

  /// 끝내기 저장에 실패하고 나갔다 돌아온 경우 적던 값
  LocalSession? _local;

  @override
  SessionState? build() => null;

  /// 시작과 복구가 동시에 불려도 한 번만 실행한다 (앱 재시작 직후 책을 누른 경우)
  Future<void>? _starting;
  Future<void> _once(Future<void> Function() start) =>
      _starting ??= start().whenComplete(() => _starting = null);

  /// 너무 오래 열린 세션이 있으면 시작하지 않고 그 세션의 끝내기 값을 돌려준다
  Future<EndArgs?> begin(MyBook book) async {
    EndArgs? stale;
    await _once(() async {
      if (state != null) return;
      // 끝나지 않은 세션이 있으면 새로 만들지 않고 그 세션을 이어간다
      final open = await _repo.openSession();
      if (open != null) {
        final b = open.isbn == book.isbn ? book : await _repo.book(open.isbn);
        if (b != null) {
          stale = await staleEnd(open, b);
          if (stale == null) await _restore(open, b);
          return;
        }
      }
      await _begin(book);
    });
    return stale;
  }

  /// 12시간 넘게 열린 세션은 이어 열지 않고 끝내기로. 기기에 적어 둔 끝 페이지와 좋아요도 넘긴다.
  Future<EndArgs?> staleEnd(SessionRow row, MyBook book) async {
    final now = DateTime.now();
    final stale = now.difference(row.startedAt) > staleAfter;
    final action = decideResume(
      row: row,
      now: now,
      lastPlayedAt: stale ? await _repo.lastPlayedAt(row.id) : null,
    );
    if (action is! EndStale) return null;
    final local = await _store.read();
    final mine = local?.id == row.id ? local : null;
    return EndArgs(
      row: row,
      book: book,
      endedAt: action.endedAt,
      endPage: mine?.endPage,
      liked: mine?.liked,
    );
  }

  /// 앱이 꺼졌다 다시 열린 세션: 같은 무드와 환경음으로 새 목록
  Future<void> restore(SessionRow row, MyBook book) => _once(() async {
    if (state != null) return;
    await _restore(row, book);
  });

  Future<void> _begin(MyBook book) async {
    final now = DateTime.now();
    final part = dayPartOf(now);
    // late는 지난 이벤트를 다시 주지 않으니 날씨를 묻기 전에 구독한다
    // (세션 저장과 음원 열기를 기다리는 사이에 도착해도 놓치지 않게)
    final late = _weather.late.first;
    final (weather, ratings, catalog, rules) = await (
      _weather.get(),
      _repo.myRatings(),
      _repo.catalog(),
      _loadRules(),
    ).wait;
    final scores = rules.score(
      book.genre ?? Genre.literature,
      weather,
      part,
      ratingWeights(ratings),
    );
    final mood = pickMood(scores, _rng);
    final ambientKey = pickAmbient(weather, part, _rng);
    final ambient = pickAmbientTrack(catalog, key: ambientKey, rng: _rng);
    final row = await _repo.createSession(
      isbn: book.isbn,
      startPage: book.currentPage,
      mood: mood,
      weather: weather,
      part: part,
      ambientKey: ambientKey,
      ambientId: ambient?.id,
    );
    _position = 0;
    _local = LocalSession(id: row.id);
    await _store.write(_local);
    await _play(row, book, catalog, ambient);
    if (weather == null) unawaited(_recordLateWeather(row.id, late));
  }

  /// 날씨가 늦게 오면 곡은 그대로 두고 기록과 아이콘에만 남긴다
  Future<void> _recordLateWeather(String id, Future<Weather> late) async {
    final w = await late;
    final s = state;
    if (s == null || s.row.id != id) return;
    final r = s.row;
    state = s.copyWith(
      row: r.copyWith(pausedMs: r.pausedMs, pausedAt: r.pausedAt, weather: w),
    );
    try {
      await _repo.setWeather(id, w);
    } catch (_) {}
  }

  Future<void> _restore(SessionRow row, MyBook book) async {
    final (catalog, next, local) = await (
      _repo.catalog(),
      _repo.nextPosition(row.id),
      _store.read(),
    ).wait;
    _position = next;
    if (local?.id == row.id) {
      _local = local;
      row = local!.applyTo(row);
    } else {
      _local = LocalSession(
        id: row.id,
        pausedMs: row.pausedMs,
        pausedAt: row.pausedAt,
      );
    }
    final ambient = pickAmbientTrack(
      catalog,
      key: row.ambientKey,
      id: row.ambientId,
      rng: _rng,
    );
    await _play(row, book, catalog, ambient);
  }

  Future<void> _play(
    SessionRow row,
    MyBook book,
    List<Track> catalog,
    Track? ambient,
  ) async {
    final playlist = buildPlaylist(catalog, row.mood, _rng);
    final local = _local;
    state = SessionState(
      row: row,
      book: book,
      ambientTitle: ambient?.label,
      hasMusic: playlist.isNotEmpty,
      musicOn: local?.musicOn ?? true,
      ambientOn: local?.ambientOn ?? true,
    );
    await _sub?.cancel();
    _sub = _audio.currentTrack.listen((t) {
      if (state == null) return;
      state = state!.copyWith(track: t, clearTrack: t == null);
      // 기록 실패는 재생을 막지 않는다
      if (t != null) _repo.appendTrack(row.id, _position++, t.id).ignore();
    });
    _audio.onUserToggle = togglePause;
    await _audio.start(
      playlist,
      ambient,
      book: book.title,
      coverUrl: book.coverUrl,
      musicOn: state!.musicOn,
      ambientOn: state!.ambientOn,
      paused: row.pausedAt != null,
    );
  }

  /// 지금 상태를 기기에 남긴다
  Future<void> _remember({DateTime? endedAt}) {
    final s = state;
    if (s == null) return Future.value();
    _local = LocalSession(
      id: s.row.id,
      pausedMs: s.row.pausedMs,
      pausedAt: endedAt ?? s.row.pausedAt,
      musicOn: s.musicOn,
      ambientOn: s.ambientOn,
      endPage: _local?.endPage,
      liked: _local?.liked,
    );
    return _store.write(_local);
  }

  Future<void> togglePause() async {
    final s = state;
    if (s == null) return;
    final now = DateTime.now();
    final r = s.row;
    final next = r.pausedAt == null
        ? r.copyWith(pausedMs: r.pausedMs, pausedAt: now)
        : r.copyWith(
            pausedMs: r.pausedMs + now.difference(r.pausedAt!).inMilliseconds,
            pausedAt: null,
          );
    state = s.copyWith(row: next);
    next.pausedAt == null ? await _audio.resumeAll() : await _audio.pauseAll();
    await _remember();
    // 오프라인이면 서버에는 못 남기지만 기기 기록과 끝내기 저장(paused_ms)이 맞춘다
    await _repo
        .setPaused(r.id, pausedAt: next.pausedAt, pausedMs: next.pausedMs)
        .then((_) {}, onError: (_) {});
  }

  Future<void> toggleMusic() async {
    final s = state;
    if (s == null) return;
    state = s.copyWith(musicOn: !s.musicOn);
    await _audio.setMusicOn(!s.musicOn);
    await _remember();
  }

  Future<void> toggleAmbient() async {
    final s = state;
    if (s == null) return;
    state = s.copyWith(ambientOn: !s.ambientOn);
    await _audio.setAmbientOn(!s.ambientOn);
    await _remember();
  }

  /// 끝내기 화면에 넘길 값. 멈춘 상태면 멈춘 시각에 끝난 것으로 본다.
  EndArgs? endArgs() {
    final s = state;
    if (s == null) return null;
    return EndArgs(
      row: s.row,
      book: s.book,
      endedAt: s.row.pausedAt ?? DateTime.now(),
      trackTitle: s.track?.title,
      coverUrl: s.track?.coverUrl,
      ambientTitle: s.ambientTitle,
      endPage: _local?.endPage,
      liked: _local?.liked,
    );
  }

  /// 읽기 끝내기: 끝낸 시각을 기기에 남기고(저장이 실패해도 시간이 더 흐르지 않게) 소리를 멈춘다
  Future<EndArgs?> end() async {
    final args = endArgs();
    if (args != null) await _remember(endedAt: args.endedAt);
    await stop();
    return args;
  }

  /// 오디오만 멈춘다. 저장은 끝내기 화면에서.
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _audio.onUserToggle = null;
    await _audio.stopAll();
    state = null;
  }

  static SoundRules? _rules;
  static Future<SoundRules> _loadRules() async =>
      _rules ??= SoundRules.fromJson(
        jsonDecode(await rootBundle.loadString('assets/sound_rules.json')),
      );
}
