import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/session/resume.dart';
import 'package:sararak/features/session/session_repository.dart';
import 'package:sararak/features/sound/sound_types.dart';

void main() {
  final now = DateTime(2026, 11, 17, 12);
  SessionRow row(Duration ago, {DateTime? pausedAt}) => SessionRow(
    id: 's',
    isbn: 'A',
    startedAt: now.subtract(ago),
    mood: Mood.calm,
    dayPart: DayPart.day,
    ambientKey: 'rain',
    pausedAt: pausedAt,
  );

  test('12시간 이내는 이어 간다', () {
    expect(
      decideResume(row: row(const Duration(hours: 11)), now: now),
      isA<ResumeSession>(),
    );
  });
  test('오래된 세션은 마지막 곡 + 10분에 끝낸다', () {
    final last = now.subtract(const Duration(hours: 10));
    final a = decideResume(
      row: row(const Duration(hours: 13)),
      now: now,
      lastPlayedAt: last,
    );
    expect((a as EndStale).endedAt, last.add(const Duration(minutes: 10)));
  });
  test('멈춘 채 꺼졌으면 멈춘 시각', () {
    final p = now.subtract(const Duration(hours: 12, minutes: 30));
    final a = decideResume(
      row: row(const Duration(hours: 13), pausedAt: p),
      now: now,
    );
    expect((a as EndStale).endedAt, p);
  });
  test('추정이 지금보다 늦으면 지금', () {
    final a = decideResume(
      row: row(const Duration(hours: 13)),
      now: now,
      lastPlayedAt: now.subtract(const Duration(minutes: 1)),
    );
    expect((a as EndStale).endedAt, now);
  });
}
