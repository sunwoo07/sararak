import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/session/session_clock.dart';

void main() {
  final t0 = DateTime.utc(2026, 11, 10, 20);

  test('멈춘 시간을 뺀다', () {
    expect(
      readTime(
        startedAt: t0,
        pausedMs: 5 * 60000,
        now: t0.add(const Duration(minutes: 47)),
      ),
      const Duration(minutes: 42),
    );
  });

  test('멈춘 상태면 pausedAt에서 시간이 멈춘다', () {
    expect(
      readTime(
        startedAt: t0,
        pausedMs: 0,
        pausedAt: t0.add(const Duration(minutes: 10)),
        now: t0.add(const Duration(hours: 3)),
      ),
      const Duration(minutes: 10),
    );
  });

  test('시계가 거꾸로 가도 음수가 되지 않는다', () {
    expect(
      readTime(
        startedAt: t0,
        pausedMs: 0,
        now: t0.subtract(const Duration(minutes: 1)),
      ),
      Duration.zero,
    );
  });

  test('오래된 세션의 끝 시각', () {
    expect(
      staleEndAt(
        startedAt: t0,
        lastPlayedAt: t0.add(const Duration(minutes: 50)),
      ),
      t0.add(const Duration(minutes: 60)),
    );
    expect(staleEndAt(startedAt: t0), t0.add(const Duration(minutes: 1)));
  });
}
