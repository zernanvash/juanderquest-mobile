import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/pixel/generated/pixel_palette.g.dart';
import 'package:juanderquest_app/core/pixel/pixel_ink.dart';
import 'package:juanderquest_app/core/theme/app_colors.dart';

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  // Plan 126e: muted and gold text must pass WCAG AA (4.5:1) on light surfaces.
  const surfaces = {
    'parchment': PixelPalette.parchment,
    'paper': PixelPalette.paper
  };
  const inks = {
    'PixelInk.muted': PixelInk.muted,
    'PixelInk.gold': PixelInk.gold,
    'AppColors.textMuted': AppColors.textMuted,
  };
  for (final ink in inks.entries) {
    for (final surface in surfaces.entries) {
      test('${ink.key} on ${surface.key} is at least 4.5:1', () {
        expect(contrast(ink.value, surface.value), greaterThanOrEqualTo(4.5));
      });
    }
  }
}
