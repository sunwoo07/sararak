import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/session/session_controller.dart';
import '../../features/session/session_repository.dart';
import '../../features/sound/replay.dart';

/// 지난 세션 카드의 다시 듣기 버튼. 화면을 벗어나거나 앱이 백그라운드로 가면 멈춘다.
class ReplayButton extends ConsumerStatefulWidget {
  const ReplayButton({super.key, required this.session});

  final PastSession session;

  @override
  ConsumerState<ReplayButton> createState() => _ReplayButtonState();
}

class _ReplayButtonState extends ConsumerState<ReplayButton>
    with AutomaticKeepAliveClientMixin {
  // dispose에서는 ref를 쓸 수 없어 미리 잡아 둔다
  late final ReplayController _replay;
  late final ProviderContainer _container;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _replay = ref.read(replayProvider.notifier);
    _container = ProviderScope.containerOf(context, listen: false);
    _life = AppLifecycleListener(
      onStateChange: (s) {
        if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) {
          _stopIfMine();
        }
      },
    );
  }

  void _stopIfMine() {
    if (_container.read(replayProvider)?.sessionId == widget.session.id) {
      _replay.stop();
    }
  }

  @override
  void dispose() {
    _life.dispose();
    // 위젯 생명주기 안에서는 provider를 바꿀 수 없어 끝난 뒤에 멈춘다
    if (_container.read(replayProvider)?.sessionId == widget.session.id) {
      Future.microtask(_replay.stop);
    }
    super.dispose();
  }

  // 재생 중인 카드는 스크롤로 캐시에서 밀려나도 dispose되지 않게 붙들어 둔다
  @override
  bool get wantKeepAlive => _playing;
  bool _playing = false;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    ref.listen(replayProvider, (_, next) {
      _playing = next?.sessionId == widget.session.id;
      updateKeepAlive();
    });
    if (widget.session.trackCount == 0) return const SizedBox.shrink();
    final playing = ref.watch(replayProvider)?.sessionId == widget.session.id;
    final sessionOpen = ref.watch(sessionControllerProvider) != null;
    return IconButton(
      icon: Icon(playing ? Icons.stop : Icons.play_arrow),
      tooltip: playing ? '멈추기' : '다시 듣기',
      onPressed: sessionOpen ? null : () => _replay.toggle(widget.session),
    );
  }
}
