import 'package:material_ui/material_ui.dart';

/// 조회 실패 때 화면 가운데에 두는 안내와 다시 불러오기 버튼
class ReloadButton extends StatelessWidget {
  const ReloadButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Text(
            '불러오지 못했어요. 인터넷 연결을 확인해 주세요.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          FilledButton(onPressed: onPressed, child: const Text('다시 불러오기')),
        ],
      ),
    ),
  );
}
