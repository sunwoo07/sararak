import 'dart:math';

import 'sound_types.dart';

/// assets/sound_rules.json: 장르 기본 점수 + 날씨, 시간대 보정
class SoundRules {
  SoundRules._(this._genre, this._weather, this._dayPart);

  factory SoundRules.fromJson(Map<String, dynamic> json) {
    Map<String, Map<Mood, double>> table(String name) => {
      for (final e in (json[name] as Map<String, dynamic>).entries)
        e.key: {
          for (final m in (e.value as Map<String, dynamic>).entries)
            Mood.fromKey(m.key)!: (m.value as num).toDouble(),
        },
    };
    return SoundRules._(table('genre'), table('weather'), table('day_part'));
  }

  final Map<String, Map<Mood, double>> _genre, _weather, _dayPart;

  Map<Mood, double> score(
    Genre genre,
    Weather? weather,
    DayPart part,
    Map<Mood, double> userWeights,
  ) {
    final s = {for (final m in Mood.values) m: 0.0};
    void add(Map<Mood, double>? t) => t?.forEach((m, v) => s[m] = s[m]! + v);
    add(_genre[genre.key]);
    if (weather != null) add(_weather[weather.key]);
    add(_dayPart[part.key]);
    add(userWeights);
    return s;
  }
}

/// 최고점 동점 중 무작위
Mood pickMood(Map<Mood, double> scores, Random rng) {
  final best = scores.values.reduce(max);
  final top = [
    for (final e in scores.entries)
      if (e.value == best) e.key,
  ];
  return top[rng.nextInt(top.length)];
}

/// 무드와 별개로 날씨, 시간대로 고른다
String pickAmbient(Weather? weather, DayPart part, Random rng) {
  String either(String a, String b) => rng.nextBool() ? a : b;
  return switch (weather) {
    Weather.rain => 'rain',
    Weather.snow => 'fireplace',
    Weather.cloudy => 'wind',
    _ => switch (part) {
      DayPart.morning || DayPart.day => either('cafe', 'birds'),
      DayPart.evening => 'cafe',
      DayPart.night => either('crickets', 'fireplace'),
    },
  };
}

/// 기록된 id의 환경음, 없거나 지워졌으면 key에 맞는 ambient 중 무작위
Track? pickAmbientTrack(
  List<Track> catalog, {
  required String key,
  String? id,
  required Random rng,
}) {
  final ambients = catalog.where((t) => t.kind == 'ambient').toList();
  for (final t in ambients) {
    if (t.id == id) return t;
  }
  final inKey = ambients.where((t) => t.moods.contains(key)).toList();
  return inKey.isEmpty ? null : inKey[rng.nextInt(inKey.length)];
}

/// 좋아요 +0.5, 별로 -0.5, 무드별 ±2로 자른다
Map<Mood, double> ratingWeights(Iterable<({Mood mood, bool liked})> ratings) {
  final w = <Mood, double>{};
  for (final r in ratings) {
    w[r.mood] = (w[r.mood] ?? 0) + (r.liked ? 0.5 : -0.5);
  }
  return w.map((m, v) => MapEntry(m, v.clamp(-2.0, 2.0)));
}

/// 무드 곡만 섞어서. 무드에 곡이 없으면 전체 음악을 섞는다.
List<Track> buildPlaylist(List<Track> catalog, Mood mood, Random rng) {
  final music = catalog.where((t) => t.kind == 'music').toList();
  final inMood = music.where((t) => t.moods.contains(mood.key)).toList();
  return (inMood.isEmpty ? music : inMood)..shuffle(rng);
}
