import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gridwell_flutter_app/ui/router.dart';

/// Pages opened with push were once reported as the page beneath them, so
/// analytics never saw the board, the completion page or the store.
void main() {
  testWidgets('pushed and replaced pages are the visible route', (tester) async {
    GoRoute page(String path) => GoRoute(path: path, builder: (_, _) => const SizedBox());
    final router = GoRouter(initialLocation: '/contents', routes: [
      ShellRoute(builder: (_, _, child) => child, routes: [page('/contents'), page('/daily')]),
      page('/play/:id'),
      page('/complete'),
      page('/store'),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Router.withConfig(config: router),
    ));
    await tester.pumpAndSettle();
    (String, String?)? now() => visibleRoute(router.routerDelegate.currentConfiguration);

    expect(now(), ('/contents', null));
    router.push('/play/coastline-sun');
    await tester.pumpAndSettle();
    expect(now(), ('/play/:id', 'coastline-sun'));
    router.pushReplacement('/complete');
    await tester.pumpAndSettle();
    expect(now(), ('/complete', null));
    router.pop();
    await tester.pumpAndSettle();
    expect(now(), ('/contents', null));
    router.push('/store');
    await tester.pumpAndSettle();
    expect(now(), ('/store', null));
    router.go('/daily');
    await tester.pumpAndSettle();
    expect(now(), ('/daily', null));
  });
}
