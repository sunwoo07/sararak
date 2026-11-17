import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/session/session_repository.dart';

void main() {
  test('fromRow와 readTime', () {
    final s = PastSession.fromRow({
      'id': 's',
      'isbn': 'A',
      'started_at': '2026-11-17T10:00:00Z',
      'ended_at': '2026-11-17T11:30:00Z',
      'paused_ms': 600000,
      'start_page': 120,
      'end_page': null,
      'moods': ['calm'],
      'weather': null,
      'time_of_day': 'night',
      'liked': true,
      'ambient_key': 'rain',
      'ambient_id': null,
      'session_tracks': [
        {'count': 3},
      ],
    });
    expect(s.readTime, const Duration(minutes: 80));
    expect(s.weather, isNull);
    expect(s.trackCount, 3);
    expect(s.startedAt.isUtc, isFalse);
  });
}
