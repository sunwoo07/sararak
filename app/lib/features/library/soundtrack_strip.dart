import 'package:material_ui/material_ui.dart';

import '../session/session_repository.dart';
import 'library_data.dart';

/// 읽은 시간에 비례하는 날씨 띠. 누를 수 없다.
class SoundtrackStrip extends StatelessWidget {
  const SoundtrackStrip({super.key, required this.sessions});

  final List<PastSession> sessions;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: SizedBox(
      height: 16,
      child: Row(
        spacing: 1,
        children: [
          for (final c in soundtrackStrip(sessions))
            Expanded(
              flex: c.flex,
              child: ColoredBox(color: c.color),
            ),
        ],
      ),
    ),
  );
}
