import 'package:material_ui/material_ui.dart';

import '../library/book_repository.dart';

typedef FinishSaveFn = Future<void> Function({int? rating, String? review});

/// 별점(0은 없음)과 감상 입력. 세션 종료 화면과 책 상세 시트가 함께 쓴다.
class FinishForm extends StatefulWidget {
  const FinishForm({
    super.key,
    this.initialRating,
    this.initialReview,
    required this.onSave,
    required this.onSkip,
  });

  final int? initialRating;
  final String? initialReview;
  final FinishSaveFn onSave;
  final VoidCallback onSkip;

  @override
  State<FinishForm> createState() => _FinishFormState();
}

class _FinishFormState extends State<FinishForm> {
  late int _rating = widget.initialRating ?? 0;
  late final _review = TextEditingController(text: widget.initialReview);
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    final text = _review.text.trim();
    try {
      await widget.onSave(
        rating: _rating == 0 ? null : _rating,
        review: text.isEmpty ? null : text,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '다 읽었어요',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '별 $i개',
                  isSelected: i <= _rating, // 채운 별을 스크린리더가 선택됨으로 읽는다
                  iconSize: 40,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  icon: Icon(i <= _rating ? Icons.star : Icons.star_border),
                  onPressed: () =>
                      setState(() => _rating = _rating == i ? 0 : i),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _review,
            maxLength: 500,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: '짧은 감상 (선택)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('저장'),
          ),
          TextButton(
            onPressed: _saving ? null : widget.onSkip,
            child: const Text('건너뛰기'),
          ),
          if (_failed)
            Text(
              '저장하지 못했습니다. 다시 시도해 주세요.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    );
  }
}

Future<void> showFinishSheet(
  BuildContext context, {
  required MyBook book,
  required FinishSaveFn onSave,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  barrierLabel: '닫기', // 기본 번역은 '스크림'으로 읽힌다
  builder: (sheet) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
    child: SingleChildScrollView(
      child: FinishForm(
        initialRating: book.rating,
        initialReview: book.review,
        onSave: ({rating, review}) async {
          await onSave(rating: rating, review: review);
          if (sheet.mounted) Navigator.pop(sheet);
        },
        onSkip: () => Navigator.pop(sheet),
      ),
    ),
  ),
);
