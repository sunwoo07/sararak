import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// 2:3 표지. url이 없거나 로드에 실패하면 책 아이콘이 든 단색 칸.
class BookCover extends StatelessWidget {
  const BookCover({super.key, required this.url, this.width = 130});

  final String? url;
  final double width;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Icon(
        Icons.menu_book,
        size: width * 0.37,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        boxShadow: coverShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          width: width,
          height: width * 1.5,
          child: url == null
              ? placeholder
              : Image.network(
                  url!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => placeholder,
                ),
        ),
      ),
    );
  }
}
