import 'dart:ui';

import 'generated/pixel_palette.g.dart';

/// Plan 126e: text colours that pass WCAG AA (at least 4.5:1) on parchment
/// (#F7EBE1) and paper (#FAF9F5). Use these for text only; outlines, fills
/// and pixel art keep the palette colours ([PixelPalette.stone] and friends).
abstract final class PixelInk {
  /// Muted captions and hints (5.3:1 on parchment, 5.9:1 on paper).
  /// [PixelPalette.stone] measures 3.8:1 on parchment.
  static const muted = Color(0xFF5B635D);

  /// Gold text on light surfaces (6.8:1 on parchment). [PixelPalette.gold]
  /// measures 4.3:1 and [PixelPalette.amber] 2.7:1.
  static const gold = PixelPalette.goldDeep;
}
