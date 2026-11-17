import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/lp_disc.dart';
import 'session_controller.dart';

/// 세션이 열린 채 홈에 있을 때 아래에 뜨는 작은 막대. 누르면 세션 화면으로 돌아간다.
class NowPlayingBar extends ConsumerWidget {
  const NowPlayingBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionControllerProvider);
    if (s == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final music = s.track?.title ?? (s.hasMusic ? '곡을 불러오는 중' : '음악 없이 읽는 중');
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Material(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push('/session/${s.book.isbn}'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
              child: Row(
                spacing: 10,
                children: [
                  LpDisc(
                    coverUrl: s.track?.coverUrl,
                    fallback: s.row.mood.color,
                    spinning: s.track != null && s.musicOn && !s.paused,
                    size: 36,
                  ),
                  Expanded(
                    child: Column(
                      // 하단 자리는 높이 제한이 없어 min이 아니면 화면 위까지 늘어난다
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          music,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                        Text(
                          s.book.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_up, semanticLabel: '세션으로'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
