import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session_repository.dart';

/// 열린 세션을 이 기기에서 본 그대로. 서버 쓰기가 오프라인으로 실패해도
/// 멈춤, 끝낸 시각, 음악과 환경음 켜짐, 끝내기에 적던 값을 잃지 않게 남겨 둔다.
class LocalSession {
  const LocalSession({
    required this.id,
    this.pausedMs = 0,
    this.pausedAt,
    this.musicOn = true,
    this.ambientOn = true,
    this.endPage,
    this.liked,
  });

  final String id;
  final int pausedMs;
  final DateTime? pausedAt;
  final bool musicOn, ambientOn;
  final int? endPage;
  final bool? liked;

  /// 같은 세션이면 기기의 멈춤 값이 서버보다 최신이다
  SessionRow applyTo(SessionRow r) =>
      r.id == id ? r.copyWith(pausedMs: pausedMs, pausedAt: pausedAt) : r;

  Map<String, Object?> toJson() => {
    'id': id,
    'paused_ms': pausedMs,
    'paused_at': pausedAt?.toUtc().toIso8601String(),
    'music_on': musicOn,
    'ambient_on': ambientOn,
    'end_page': endPage,
    'liked': liked,
  };

  factory LocalSession.fromJson(Map<String, dynamic> j) => LocalSession(
    id: j['id'] as String,
    pausedMs: j['paused_ms'] as int? ?? 0,
    pausedAt: j['paused_at'] == null
        ? null
        : DateTime.parse(j['paused_at'] as String),
    musicOn: j['music_on'] as bool? ?? true,
    ambientOn: j['ambient_on'] as bool? ?? true,
    endPage: j['end_page'] as int?,
    liked: j['liked'] as bool?,
  );
}

final sessionLocalProvider = Provider((ref) => SessionLocalStore());

/// 기기 저장 실패는 세션을 막지 않는다(읽기는 null, 쓰기는 무시)
class SessionLocalStore {
  static const _key = 'open_session';

  Future<LocalSession?> read() async {
    try {
      final s = await SharedPreferencesAsync().getString(_key);
      return s == null ? null : LocalSession.fromJson(jsonDecode(s));
    } catch (_) {
      return null;
    }
  }

  Future<void> write(LocalSession? s) async {
    try {
      final p = SharedPreferencesAsync();
      s == null
          ? await p.remove(_key)
          : await p.setString(_key, jsonEncode(s.toJson()));
    } catch (_) {}
  }
}
