// Dev one-tap sign-in: offered only off production, and it uses /auth/demo-login.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/network/api_base_url.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/auth/screens/login_screen.dart';

class _FakeAuth extends AuthNotifier {
  _FakeAuth() : super(ApiClient(), AuthRefreshNotifier()) {
    state = AuthState();
  }

  int demoLogins = 0;

  @override
  Future<bool> loginAsDemo({String seedId = 'user-1'}) async {
    demoLogins++;
    return true;
  }
}

Future<_FakeAuth> _pump(WidgetTester tester, String baseUrl) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final auth = _FakeAuth();
  final client = ApiClient()..dio.options.baseUrl = baseUrl;
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authProvider.overrideWith((ref) => auth),
      apiClientProvider.overrideWithValue(client),
    ],
    child: MaterialApp(theme: AppTheme.pixel, home: const LoginScreen()),
  ));
  await tester.pump();
  return auth;
}

void main() {
  const devButton = ValueKey('auth_dev_sign_in');

  testWidgets('a local preview API offers one-tap dev sign-in', (tester) async {
    final auth = await _pump(tester, localApiBaseUrl);
    await tester.scrollUntilVisible(find.byKey(devButton), 180,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(devButton));
    await tester.pump();
    expect(auth.demoLogins, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the production API never shows dev sign-in', (tester) async {
    await _pump(tester, productionApiBaseUrl);
    expect(find.byKey(devButton), findsNothing);
  });
}
