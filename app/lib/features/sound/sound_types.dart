import 'package:material_ui/material_ui.dart';

/// 키 문자열은 DB, sound_rules.json, Edge Function과 같다.
enum Genre {
  literature('literature', Icons.auto_stories, '문학과 에세이'),
  mystery('mystery', Icons.search, '미스터리, 스릴러, 호러'),
  sfFantasy('sf_fantasy', Icons.rocket_launch, 'SF와 판타지'),
  poetry('poetry', Icons.edit_note, '시'),
  humanities('humanities', Icons.account_balance, '인문, 철학, 역사'),
  practical('practical', Icons.trending_up, '경제, 실용, 자기계발'),
  science('science', Icons.science, '과학');

  const Genre(this.key, this.icon, this.label);
  final String key;
  final IconData icon;
  final String label;

  static Genre? fromKey(String? k) => _byKey(values, k, (v) => v.key);
}

enum Weather {
  clear('clear', Icons.wb_sunny),
  cloudy('cloudy', Icons.cloud),
  rain('rain', Icons.umbrella),
  snow('snow', Icons.ac_unit);

  const Weather(this.key, this.icon);
  final String key;
  final IconData icon;

  static Weather? fromKey(String? k) => _byKey(values, k, (v) => v.key);
}

enum DayPart {
  morning('morning', Icons.wb_twilight, '아침'),
  day('day', Icons.light_mode, '낮'),
  evening('evening', Icons.nights_stay, '저녁'),
  night('night', Icons.dark_mode, '밤');

  const DayPart(this.key, this.icon, this.label);
  final String key;
  final IconData icon;
  final String label;

  static DayPart? fromKey(String? k) => _byKey(values, k, (v) => v.key);
}

/// color는 앨범 커버가 없을 때 LP 라벨 색
enum Mood {
  calm('calm', Color(0xFF9FB3C8)),
  warm('warm', Color(0xFFD9A441)),
  dreamy('dreamy', Color(0xFFB9A7D9)),
  tense('tense', Color(0xFF1F5C5C)),
  dark('dark', Color(0xFF2B2B2E)),
  melancholy('melancholy', Color(0xFF8A8F96)),
  focus('focus', Color(0xFF7A8450)),
  bright('bright', Color(0xFFE8D44D)),
  epic('epic', Color(0xFF7A2E3A)),
  wonder('wonder', Color(0xFF2E3A6B));

  const Mood(this.key, this.color);
  final String key;
  final Color color;

  static Mood? fromKey(String? k) => _byKey(values, k, (v) => v.key);
}

T? _byKey<T>(List<T> values, String? k, String Function(T) key) {
  for (final v in values) {
    if (key(v) == k) return v;
  }
  return null;
}

/// 아침 5~11시, 낮 11~17시, 저녁 17~21시, 밤 21~5시
DayPart dayPartOf(DateTime local) => switch (local.hour) {
  >= 5 && < 11 => DayPart.morning,
  >= 11 && < 17 => DayPart.day,
  >= 17 && < 21 => DayPart.evening,
  _ => DayPart.night,
};

/// 환경음 키(matching.dart의 pickAmbient)별 이름
const _ambientNames = {
  'rain': '빗소리',
  'fireplace': '장작 타는 소리',
  'wind': '바람 소리',
  'cafe': '카페 소음',
  'birds': '새소리',
  'crickets': '귀뚜라미 소리',
};

class Track {
  const Track({
    required this.id,
    required this.kind,
    required this.title,
    required this.url,
    required this.moods,
    this.artist,
    this.coverUrl,
  });

  final String id;
  final String kind; // 'music' | 'ambient'
  final String title;
  final String? artist;
  final String url;
  final String? coverUrl;
  final List<String> moods;

  /// 화면에 보이는 이름. 환경음은 원제(영어 파일 제목) 대신 앱이 정한 한국어 이름.
  /// 출처 표기(크레딧)는 원제 title을 쓴다.
  String get label {
    if (kind != 'ambient') return title;
    for (final m in moods) {
      if (_ambientNames[m] case final n?) return n;
    }
    return title;
  }

  factory Track.fromRow(
    Map<String, dynamic> row,
    String Function(String path) publicUrl,
  ) => Track(
    id: row['id'] as String,
    kind: row['kind'] as String,
    title: row['title'] as String,
    artist: row['artist'] as String?,
    url: publicUrl(row['storage_path'] as String),
    coverUrl: row['cover_url'] as String?,
    moods: List<String>.from(row['moods'] as List? ?? const []),
  );
}
