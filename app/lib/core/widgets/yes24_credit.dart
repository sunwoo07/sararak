import 'package:material_ui/material_ui.dart';

/// YES24 Open API 이용 조건: 출처 표기
class Yes24Credit extends StatelessWidget {
  const Yes24Credit({super.key});

  @override
  Widget build(BuildContext context) => Text(
    '도서 정보 제공: 예스24',
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.bodySmall,
  );
}
