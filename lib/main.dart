import 'dart:ui';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'app/app.dart';
import 'core/network/api_client.dart';
import 'core/pixel/pixel_background.dart';
import 'core/pixel/pixel_theme.dart';
import 'core/services/push_service.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PixelFonts.registerLicences();
  await PixelShaders.load();

  // Catch any unhandled synchronous Flutter framework errors
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('[FlutterError] ${details.exceptionAsString()}');
  };

  // Catch any unhandled asynchronous platform errors
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('[PlatformDispatcher Error] $error\n$stack');
    return true; // Handled, prevent app termination
  };

  await ApiClient.initAppInfo();
  await ApiClient.applyStoredServerOverride();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('[Firebase] Initialized successfully with options');
  } catch (e) {
    debugPrint('[Firebase] Initialization note (continuing safely): $e');
  }

  // Push notifications background listener registration
  try {
    final container = ProviderContainer();
    await container.read(pushServiceProvider).init();
  } catch (e) {
    debugPrint('[Push] Startup init note: $e');
  }

  const app = ProviderScope(
    child: JuanderQuestApp(),
  );

  // Plan 128.3: Sentry crash reporting, only in builds given SENTRY_DSN (the
  // release workflow). Errors plus 10% of timings in release builds; no IPs or
  // user data, no Session Replay. Sentry chains the error handlers set above.
  const sentryDsn = String.fromEnvironment('SENTRY_DSN');
  if (sentryDsn.isEmpty) {
    runApp(app);
    return;
  }
  await SentryFlutter.init(
    (options) {
      options.dsn = sentryDsn;
      options.environment = kReleaseMode ? 'production' : 'development';
      options.tracesSampleRate = kReleaseMode ? 0.1 : 1.0;
      options.sendDefaultPii = false;
    },
    appRunner: () => runApp(app),
  );
}
