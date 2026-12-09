import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Plan 133 WP-3: shown when a check-in uses a fake GPS position.
const String kMockLocationMessage = 'Disable mock location apps to check in.';

/// True when [pos] comes from a mock-location app. Release builds only, so
/// debug builds on emulators (which report mocked fixes) still work.
bool isMockedFix(Position? pos) => kReleaseMode && (pos?.isMocked ?? false);
