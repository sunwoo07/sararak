import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../session/session_repository.dart';
import '../sound/sound_types.dart';
import 'book_repository.dart';

/// 완독한 책, 최근 완독 순
List<MyBook> sortFinished(Iterable<MyBook> books) {
  final r = books.where((b) => b.finishedAt != null).toList();
  r.sort((a, b) => b.finishedAt!.compareTo(a.finishedAt!));
  return r;
}

({int count, Duration total}) bookStats(Iterable<PastSession> s) =>
    (count: s.length, total: s.fold(Duration.zero, (t, e) => t + e.readTime));

/// 좋아요한 세션 중 가장 늦은 것
PastSession? representative(Iterable<PastSession> s) {
  PastSession? best;
  for (final e in s) {
    if (e.liked != true) continue;
    if (best == null || e.startedAt.isAfter(best.startedAt)) best = e;
  }
  return best;
}

/// 시작 순으로 읽은 시간만큼 너비를 갖는 날씨 띠
List<({Color color, int flex})> soundtrackStrip(Iterable<PastSession> s) {
  final sorted = s.toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  return [
    for (final e in sorted)
      (color: weatherColor(e.weather), flex: max(1, e.readTime.inMinutes)),
  ];
}

Color weatherColor(Weather? w) => switch (w) {
  Weather.clear => const Color(0xFFF2C14E),
  Weather.cloudy => const Color(0xFF9AA5B1),
  Weather.rain => const Color(0xFF5B7DB1),
  Weather.snow => const Color(0xFFDCE6F0),
  null => const Color(0xFFBDBDBD),
};

String weatherLabel(Weather? w) => switch (w) {
  Weather.clear => '맑음',
  Weather.cloudy => '흐림',
  Weather.rain => '비',
  Weather.snow => '눈',
  null => '날씨 모름',
};

/// 띠를 볼 수 없는 사용자에게 줄 요약. 많은 날씨부터: "맑음 2회, 비 1회"
String soundtrackSummary(Iterable<PastSession> s) {
  final n = <Weather?, int>{};
  for (final e in s) {
    n[e.weather] = (n[e.weather] ?? 0) + 1;
  }
  final order = n.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in order) '${weatherLabel(e.key)} ${e.value}회']
      .join(', ');
}
