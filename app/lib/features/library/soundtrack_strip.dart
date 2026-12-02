import 'package:material_ui/material_ui.dart';

import '../session/session_repository.dart';
import 'library_data.dart';

/// 읽은 시간에 비례하는 날씨 띠. 누를 수 없다.
class SoundtrackStrip extends StatelessWidget {
  const SoundtrackStrip({super.key, required this.sessions});

  final List<PastSession> sessions;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '세션 날씨: ${soundtrackSummary(sessions)}',
    child: ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 12,
        child: Row(
          // 내용 없는 ColoredBox는 높이 0이 되므로 칸이 띠 높이를 채우게 한다
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
    ),
  );
}
