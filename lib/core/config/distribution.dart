import 'package:flutter/foundation.dart';

/// Plan 133 WP-3: which store this build is for.
///
/// Play builds pass `--dart-define=DISTRIBUTION=play` (with `--flavor play`).
/// Everything else (the GitHub APK, debug, `.artest`) is the sideload build.
const String kDistribution =
    String.fromEnvironment('DISTRIBUTION', defaultValue: 'sideload');

/// True for the Google Play build: no APK self-updater, no developer tools.
const bool kPlayDistribution = kDistribution == 'play';

/// Developer tools and test routes. On in debug and in every sideload build
/// (the orchestrator's `.artest` phone build is release-mode and needs the
/// API server switch); off in the Play build.
const bool kDevToolsEnabled = !kReleaseMode || !kPlayDistribution;

/// The app's Play Store listing, where Play builds send travelers to update.
const String kPlayStoreUrl =
    'https://play.google.com/store/apps/details?id=dev.zernanvash.juanderquest';
