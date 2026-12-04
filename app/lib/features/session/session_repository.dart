import 'dart:math';

import '../../main.dart';
import '../library/book_repository.dart' as books;
import '../sound/matching.dart';
import '../sound/sound_types.dart';
import 'session_clock.dart' as clock;
import 'session_local.dart';

class SessionRow {
  const SessionRow({
    required this.id,
    required this.isbn,
    required this.startedAt,
    required this.mood,
    required this.dayPart,
    required this.ambientKey,
    this.ambientId,
    this.pausedMs = 0,
    this.pausedAt,
    this.startPage,
    this.weather,
  });

  final String id, isbn, ambientKey;
  final String? ambientId;
  final DateTime startedAt;
  final int pausedMs;
  final DateTime? pausedAt;
  final int? startPage;
  final Mood mood;
  final Weather? weather;
  final DayPart dayPart;

  SessionRow copyWith({required int pausedMs, required DateTime? pausedAt}) =>
      SessionRow(
        id: id,
        isbn: isbn,
        startedAt: startedAt,
        mood: mood,
        dayPart: dayPart,
        ambientKey: ambientKey,
        ambientId: ambientId,
        startPage: startPage,
        weather: weather,
        pausedMs: pausedMs,
        pausedAt: pausedAt,
      );

  SessionRow withWeather(Weather w) => SessionRow(
    id: id,
    isbn: isbn,
    startedAt: startedAt,
    mood: mood,
    dayPart: dayPart,
    ambientKey: ambientKey,
    ambientId: ambientId,
    startPage: startPage,
    weather: w,
    pausedMs: pausedMs,
    pausedAt: pausedAt,
  );

  factory SessionRow.fromRow(Map<String, dynamic> r) {
    DateTime? t(String k) => r[k] == null ? null : DateTime.parse(r[k]);
    return SessionRow(
      id: r['id'],
      isbn: r['isbn'],
      startedAt: t('started_at')!,
      pausedMs: (r['paused_ms'] as num).toInt(),
      pausedAt: t('paused_at'),
      startPage: r['start_page'],
      mood: Mood.fromKey((r['moods'] as List).first as String) ?? Mood.calm,
      weather: Weather.fromKey(r['weather']),
      dayPart: DayPart.fromKey(r['time_of_day']) ?? DayPart.day,
      ambientKey: r['ambient_key'] ?? '',
      ambientId: r['ambient_id'],
    );
  }
}

/// 끝난 세션 한 건 (시각은 기기 현지 시간)
class PastSession {
  const PastSession({
    required this.id,
    required this.isbn,
    required this.startedAt,
    required this.endedAt,
    required this.pausedMs,
    required this.mood,
    required this.dayPart,
    required this.ambientKey,
    required this.trackCount,
    this.startPage,
    this.endPage,
    this.weather,
    this.liked,
    this.ambientId,
  });

  final String id, isbn, ambientKey;
  final String? ambientId;
  final DateTime startedAt, endedAt;
  final int pausedMs, trackCount;
  final int? startPage, endPage;
  final Mood mood;
  final Weather? weather;
  final DayPart dayPart;
  final bool? liked;

  Duration get readTime =>
      clock.readTime(startedAt: startedAt, pausedMs: pausedMs, now: endedAt);

  factory PastSession.fromRow(Map<String, dynamic> r) {
    final counts = r['session_tracks'] as List?;
    return PastSession(
      id: r['id'],
      isbn: r['isbn'],
      startedAt: DateTime.parse(r['started_at']).toLocal(),
      endedAt: DateTime.parse(r['ended_at']).toLocal(),
      pausedMs: (r['paused_ms'] as num).toInt(),
      startPage: r['start_page'],
      endPage: r['end_page'],
      mood:
          Mood.fromKey((r['moods'] as List).firstOrNull as String?) ??
          Mood.calm,
      weather: Weather.fromKey(r['weather']),
      dayPart: DayPart.fromKey(r['time_of_day']) ?? DayPart.day,
      liked: r['liked'],
      ambientKey: r['ambient_key'] ?? '',
      ambientId: r['ambient_id'],
      trackCount: counts == null || counts.isEmpty
          ? 0
          : (counts.first['count'] as num).toInt(),
    );
  }
}

const _cols =
    'id, isbn, started_at, paused_ms, paused_at, start_page, moods, weather, time_of_day, ambient_key, ambient_id';

class SessionRepository {
  const SessionRepository();

  Future<SessionRow> createSession({
    required String isbn,
    required int startPage,
    required Mood mood,
    required Weather? weather,
    required DayPart part,
    required String ambientKey,
    required String? ambientId,
  }) async {
    final row = await supabase
        .from('reading_sessions')
        .insert({
          // 끝 시각과 타이머가 기기 시계를 쓰므로 시작도 기기 시계로 맞춘다
          'started_at': DateTime.now().toUtc().toIso8601String(),
          'isbn': isbn,
          'start_page': startPage,
          'moods': [mood.key],
          'weather': weather?.key,
          'time_of_day': part.key,
          'ambient_key': ambientKey,
          'ambient_id': ambientId,
        })
        .select(_cols)
        .single();
    return SessionRow.fromRow(row);
  }

  Future<void> appendTrack(String sessionId, int position, String trackId) =>
      supabase.from('session_tracks').insert({
        'session_id': sessionId,
        'position': position,
        'track_id': trackId,
      });

  /// 다음 곡 위치. 중간 기록이 실패해 빈칸이 있어도 겹치지 않게 최댓값 + 1.
  Future<int> nextPosition(String sessionId) async {
    final row = await supabase
        .from('session_tracks')
        .select('position')
        .eq('session_id', sessionId)
        .order('position', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? 0 : (row['position'] as int) + 1;
  }

  Future<books.MyBook?> book(String isbn) => books.myBook(isbn);

  Future<void> setWeather(String id, Weather w) => supabase
      .from('reading_sessions')
      .update({'weather': w.key})
      .eq('id', id);

  Future<void> setPaused(
    String id, {
    DateTime? pausedAt,
    required int pausedMs,
  }) => supabase
      .from('reading_sessions')
      .update({
        'paused_at': pausedAt?.toUtc().toIso8601String(),
        'paused_ms': pausedMs,
      })
      .eq('id', id);

  /// 끝나지 않은 세션 중 최신. 오프라인이라 서버에 못 남긴 멈춤, 끝낸 시각은 기기 값으로 덮는다.
  Future<SessionRow?> openSession() async {
    final row = await supabase
        .from('reading_sessions')
        .select(_cols)
        .isFilter('ended_at', null)
        .order('started_at', ascending: false)
        .limit(1)
        .maybeSingle();
    if (row == null) return null;
    final r = SessionRow.fromRow(row);
    return (await SessionLocalStore().read())?.applyTo(r) ?? r;
  }

  Future<DateTime?> lastPlayedAt(String id) async {
    final row = await supabase
        .from('session_tracks')
        .select('played_at')
        .eq('session_id', id)
        .order('played_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : DateTime.parse(row['played_at']);
  }

  Future<void> finish(
    String id, {
    required DateTime endedAt,
    required int pausedMs,
    int? endPage,
    bool? liked,
  }) => supabase
      .from('reading_sessions')
      .update({
        'ended_at': endedAt.toUtc().toIso8601String(),
        // 일시정지 기록이 오프라인으로 실패했어도 화면에 보인 시간과 맞춘다
        'paused_ms': pausedMs,
        'end_page': endPage,
        'liked': liked,
        'paused_at': null,
      })
      .eq('id', id);

  Future<void> discard(String id) =>
      supabase.from('reading_sessions').delete().eq('id', id);

  Future<void> setCurrentPage(String isbn, int page) => supabase
      .from('user_books')
      .update({'current_page': page})
      .eq('isbn', isbn);

  Future<void> markFinished(String isbn) => supabase
      .from('user_books')
      .update({'finished_at': DateTime.now().toUtc().toIso8601String()})
      .eq('isbn', isbn);

  /// 평가한 세션의 (고른 무드, 좋아요 여부)
  Future<List<({Mood mood, bool liked})>> myRatings() async {
    final rows = await supabase
        .from('reading_sessions')
        .select('moods, liked')
        .not('liked', 'is', null)
        // 최대 1000행이라 넘치면 오래된 것부터 버리도록 순서를 정한다
        .order('started_at', ascending: false);
    return [
      for (final r in rows)
        if (Mood.fromKey((r['moods'] as List).firstOrNull as String?)
            case final m?)
          (mood: m, liked: r['liked'] as bool),
    ];
  }

  /// 끝난 세션, 시작 시각 오름차순
  Future<List<PastSession>> endedSessions({
    DateTime? from,
    DateTime? to,
    String? isbn,
  }) async {
    var q = supabase
        .from('reading_sessions')
        .select('$_cols, ended_at, end_page, liked, session_tracks(count)')
        .not('ended_at', 'is', null);
    if (from != null) q = q.gte('started_at', from.toUtc().toIso8601String());
    if (to != null) q = q.lt('started_at', to.toUtc().toIso8601String());
    if (isbn != null) q = q.eq('isbn', isbn);
    final rows = await q.order('started_at', ascending: true);
    return rows.map(PastSession.fromRow).toList();
  }

  /// 그 세션에서 튼 곡(순서대로)과 환경음. 지워진 곡은 뺀다.
  Future<({List<Track> music, Track? ambient})> replayOf(PastSession s) async {
    final rows = await supabase
        .from('session_tracks')
        .select(
          'track_id, tracks(id, kind, title, artist, storage_path, cover_url, moods)',
        )
        .eq('session_id', s.id)
        .order('position', ascending: true);
    final bucket = supabase.storage.from('tracks');
    final music = [
      for (final r in rows)
        if (r['track_id'] != null && r['tracks'] != null)
          Track.fromRow(
            r['tracks'] as Map<String, dynamic>,
            bucket.getPublicUrl,
          ),
    ];
    final ambient = pickAmbientTrack(
      await catalog(),
      key: s.ambientKey,
      id: s.ambientId,
      rng: Random(),
    );
    return (music: music, ambient: ambient);
  }

  Future<List<Track>> catalog() async {
    final rows = await supabase
        .from('tracks')
        .select('id, kind, title, artist, storage_path, cover_url, moods');
    final bucket = supabase.storage.from('tracks');
    return [for (final r in rows) Track.fromRow(r, bucket.getPublicUrl)];
  }
}
