import '../../main.dart';
import '../library/book_repository.dart' as books;
import '../sound/sound_types.dart';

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

  /// 끝나지 않은 세션 중 최신
  Future<SessionRow?> openSession() async {
    final row = await supabase
        .from('reading_sessions')
        .select(_cols)
        .isFilter('ended_at', null)
        .order('started_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : SessionRow.fromRow(row);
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
        .not('liked', 'is', null);
    return [
      for (final r in rows)
        if (Mood.fromKey((r['moods'] as List).firstOrNull as String?)
            case final m?)
          (mood: m, liked: r['liked'] as bool),
    ];
  }

  Future<List<Track>> catalog() async {
    final rows = await supabase
        .from('tracks')
        .select('id, kind, title, artist, storage_path, cover_url, moods');
    final bucket = supabase.storage.from('tracks');
    return [for (final r in rows) Track.fromRow(r, bucket.getPublicUrl)];
  }
}
