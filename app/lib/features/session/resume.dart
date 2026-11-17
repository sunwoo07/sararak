import 'session_clock.dart';
import 'session_repository.dart';

/// 앱이 꺼졌다 켜졌을 때 열린 세션을 어떻게 할지
sealed class ResumeAction {
  const ResumeAction();
}

class ResumeSession extends ResumeAction {
  const ResumeSession();
}

class EndStale extends ResumeAction {
  const EndStale(this.endedAt);
  final DateTime endedAt;
}

/// 너무 오래된 세션은 끝내기로: 멈춘 채 꺼졌으면 멈춘 시각, 추정이 지금보다 늦으면 지금
ResumeAction decideResume({
  required SessionRow row,
  required DateTime now,
  DateTime? lastPlayedAt,
}) {
  if (now.difference(row.startedAt) <= staleAfter) return const ResumeSession();
  final guess = staleEndAt(
    startedAt: row.startedAt,
    lastPlayedAt: lastPlayedAt,
  );
  return EndStale(row.pausedAt ?? (guess.isAfter(now) ? now : guess));
}
