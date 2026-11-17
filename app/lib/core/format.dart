/// 분 단위 내림. 정각은 분을 생략한다.
String formatReadTime(Duration d) {
  final m = d.inMinutes;
  if (m < 60) return '$m분';
  return m % 60 == 0 ? '${m ~/ 60}시간' : '${m ~/ 60}시간 ${m % 60}분';
}

String formatMonthDay(DateTime d) => '${d.month}월 ${d.day}일';
