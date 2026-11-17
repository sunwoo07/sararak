import 'package:material_ui/material_ui.dart';

/// 앱 글자 로고. 브랜드 로고 파일이 생기면 이 위젯 안만 바꾼다.
class SararakLogo extends StatelessWidget {
  const SararakLogo({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      '사라락',
      style: theme.textTheme.titleLarge?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
      ),
    );
  }
}
