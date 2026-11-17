import 'package:material_ui/material_ui.dart';

/// 가운데 라벨이 앨범 커버(없으면 무드 색)인 LP. spinning이 false면 그 각도에서 멈춘다.
class LpDisc extends StatefulWidget {
  const LpDisc({
    super.key,
    required this.coverUrl,
    required this.fallback,
    required this.spinning,
    this.size = 64,
  });

  final String? coverUrl;
  final Color fallback;
  final bool spinning;
  final double size;

  @override
  State<LpDisc> createState() => _LpDiscState();
}

class _LpDiscState extends State<LpDisc> with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void initState() {
    super.initState();
    if (widget.spinning) _spin.repeat();
  }

  @override
  void didUpdateWidget(LpDisc old) {
    super.didUpdateWidget(old);
    if (widget.spinning && !_spin.isAnimating) _spin.repeat();
    if (!widget.spinning && _spin.isAnimating) _spin.stop();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.size * 0.4;
    final cover = widget.coverUrl;
    return Semantics(
      label: widget.spinning ? '음악 재생 중' : '음악 멈춤',
      child: RotationTransition(
        turns: _spin,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [Color(0xFF222222), Color(0xFF111111), Color(0xFF222222)],
              stops: [0.5, 0.8, 1],
            ),
          ),
          alignment: Alignment.center,
          child: ClipOval(
            child: SizedBox.square(
              dimension: label,
              child: cover == null
                  ? ColoredBox(color: widget.fallback)
                  : Image.network(
                      cover,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          ColoredBox(color: widget.fallback),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
