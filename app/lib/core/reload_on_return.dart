import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// 다른 탭이나 화면에 갔다가 [returnPath]로 돌아오면 [onReturn]을 부른다.
/// 다른 탭에서 책을 추가, 삭제, 완독하거나 세션을 끝낸 결과가 이렇게 반영된다.
mixin ReloadOnReturn<T extends StatefulWidget> on State<T> {
  String get returnPath;
  void onReturn();

  GoRouter? _router;
  bool _here = true;

  void _onRoute() {
    final here = _router!.routeInformationProvider.value.uri.path == returnPath;
    if (here && !_here) onReturn();
    _here = here;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = GoRouter.maybeOf(context);
    if (r == _router) return;
    _router?.routerDelegate.removeListener(_onRoute);
    _router = r?..routerDelegate.addListener(_onRoute);
    _here = true;
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_onRoute);
    super.dispose();
  }
}
