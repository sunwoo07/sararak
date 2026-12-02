import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/widgets/book_cover.dart';
import '../../core/widgets/lp_disc.dart';
import '../../core/widgets/reason_icons.dart';
import '../../core/widgets/replay_button.dart';
import '../library/book_repository.dart';
import '../session/session_repository.dart';
import '../sound/replay.dart';
import 'records_data.dart';

class SessionCard extends ConsumerWidget {
  const SessionCard({super.key, required this.session, required this.book});

  final PastSession session;
  final MyBook? book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final replay = ref.watch(replayProvider);
    final playing = replay?.sessionId == session.id;
    final range = pageRange(session);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(url: book?.coverUrl, width: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book?.title ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [formatReadTime(session.readTime), ?range].join('  '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  ReasonIcons(
                    genre: book?.genre,
                    weather: session.weather,
                    dayPart: session.dayPart,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                // 장식이라 카드 라벨에 "음악 멈춤"이 섞이지 않게 뺀다
                ExcludeSemantics(
                  child: LpDisc(
                    size: 40,
                    spinning: playing,
                    coverUrl: playing ? replay?.track?.coverUrl : null,
                    fallback: session.mood.color,
                  ),
                ),
                ReplayButton(session: session),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
