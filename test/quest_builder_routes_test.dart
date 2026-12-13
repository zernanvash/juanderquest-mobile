import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:juanderquest_app/app/router.dart';

// Plan 73: the builder buttons push these paths; each must match a real route
// (a /spots/... path once fell through to "Page Not Found" on the phone).
void main() {
  testWidgets('quest builder paths resolve in the app router', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    for (final path in const [
      '/explore/some-spot-1a2b3c/quests/new',
      '/quests/q-1/edit',
      '/quests/q-1/qr-sheet',
    ]) {
      final match = router.configuration.findMatch(Uri.parse(path));
      expect(match.isError, isFalse, reason: '$path has no route');
      expect(match.uri.path, path);
    }
  });

  // Beta #11: Settings > Edit profile pushed /profile/edit (a profile-shell
  // route) from the root-level Settings route and drew a blank page. It now
  // pushes this root-level path, which opens the Dressing Room on INFO.
  testWidgets('Settings edit-profile path is a root-level settings route',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    final match = router.configuration
        .findMatch(Uri.parse('/settings/appearance?tab=info'));
    expect(match.isError, isFalse);
    expect(match.matches.last.matchedLocation, '/settings/appearance');
  });
}
