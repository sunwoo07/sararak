import 'package:material_ui/material_ui.dart';

import '../../features/sound/sound_types.dart';

/// 맑은 저녁과 밤은 해 대신 달
IconData weatherIcon(Weather w, DayPart d) =>
    w == Weather.clear && (d == DayPart.evening || d == DayPart.night)
    ? Icons.nightlight_round
    : w.icon;

/// 선곡 이유: 장르, 날씨, 시간대 아이콘만. 값이 없는 것은 뺀다.
class ReasonIcons extends StatelessWidget {
  const ReasonIcons({
    super.key,
    required this.genre,
    required this.weather,
    required this.dayPart,
  });

  final Genre? genre;
  final Weather? weather;
  final DayPart dayPart;

  @override
  Widget build(BuildContext context) {
    final w = weather;
    final icons = [
      genre?.icon,
      if (w != null) weatherIcon(w, dayPart),
      dayPart.icon,
    ].nonNulls;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          for (final i in icons)
            Icon(
              i,
              size: 16,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}
