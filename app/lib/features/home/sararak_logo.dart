import 'package:material_ui/material_ui.dart';

/// 홈 머리줄 로고(상징과 글자). 색은 PNG에 들어 있어 밝기에 따라 파일만 고른다.
class SararakLogo extends StatelessWidget {
  const SararakLogo({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      dark ? 'assets/brand/logo_dark.png' : 'assets/brand/logo.png',
      height: 28,
      semanticLabel: '사라락',
    );
  }
}
