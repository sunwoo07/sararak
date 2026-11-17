import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sararak/features/library/soundtrack_strip.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

PastSession past(int minutes) => PastSession(
  id: '$minutes',
  isbn: 'A',
  startedAt: DateTime(2026, 11, 17, 10),
  endedAt: DateTime(2026, 11, 17, 10, minutes),
  pausedMs: 0,
  mood: Mood.calm,
  dayPart: DayPart.day,
  ambientKey: 'rain',
  trackCount: 1,
);

void main() {
  testWidgets('띠의 색 칸이 띠 높이만큼 보인다', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SoundtrackStrip(sessions: [past(10), past(20)])),
      ),
    );
    final boxes = find.descendant(
      of: find.byType(SoundtrackStrip),
      matching: find.byType(ColoredBox),
    );
    expect(boxes, findsNWidgets(2));
    for (final e in boxes.evaluate()) {
      expect(t.getSize(find.byWidget(e.widget)).height, 16);
    }
  });
}
