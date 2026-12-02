import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../library/book_repository.dart';
import 'session_controller.dart';

enum _Choice { current, endAndStart }

/// 책의 세션 화면을 연다. 다른 책 세션이 열려 있으면 먼저 묻는다.
/// [book]을 주면 세션 화면이 책을 다시 읽지 않는다.
Future<void> openSession(
  BuildContext context,
  String isbn, {
  MyBook? book,
}) async {
  // 연타해도 세션 화면이 겹쳐 쌓이지 않게: 이미 세션 화면이 위에 있으면 무시
  final at = GoRouter.of(context).state.matchedLocation;
  if (at.startsWith('/session/')) return;
  final container = ProviderScope.containerOf(context);
  final open = container.read(sessionControllerProvider);
  if (open == null || open.book.isbn == isbn) {
    await context.push('/session/$isbn', extra: book);
    return;
  }
  final choice = await showDialog<_Choice>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('읽는 중인 책이 있어요'),
      content: Text('『${open.book.title}』 세션을 끝내고 이 책을 시작할까요?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _Choice.current),
          child: const Text('읽던 책으로'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _Choice.endAndStart),
          child: const Text('끝내고 시작'),
        ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;
  if (choice == _Choice.current) {
    await context.push('/session/${open.book.isbn}');
    return;
  }
  final c = container.read(sessionControllerProvider.notifier);
  final args = (await c.end())?.withNext(isbn);
  if (context.mounted) context.go('/session/end', extra: args);
}
