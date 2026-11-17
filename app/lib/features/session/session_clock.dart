/// 읽은 시간 = (멈춘 상태면 pausedAt, 아니면 now) - startedAt - 멈춘 시간 합
Duration readTime({
  required DateTime startedAt,
  required int pausedMs,
  DateTime? pausedAt,
  required DateTime now,
}) {
  final d =
      (pausedAt ?? now).difference(startedAt) -
      Duration(milliseconds: pausedMs);
  return d.isNegative ? Duration.zero : d;
}

/// 이보다 오래 열린 세션은 복구하지 않고 끝내기 화면으로 보낸다
const staleAfter = Duration(hours: 12);

/// 1분 미만 세션은 저장하지 않는다
const minSession = Duration(minutes: 1);

/// 오래된 세션의 끝 시각: 마지막 곡 재생 + 10분, 곡 기록이 없으면 시작 + 1분
DateTime staleEndAt({required DateTime startedAt, DateTime? lastPlayedAt}) =>
    lastPlayedAt?.add(const Duration(minutes: 10)) ??
    startedAt.add(const Duration(minutes: 1));
