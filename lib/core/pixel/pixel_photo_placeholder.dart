import 'package:flutter/widgets.dart';

import 'generated/pixel_palette.g.dart';
import 'pixel_art.dart';
import 'pixel_background.dart';
import 'pixel_text_3d.dart';

/// 16×12 pixel camera drawn by [PixelPhotoPlaceholder] by default.
const pixelPhotoCameraArt = PixelArt('pixelPhotoCamera', [
  '................',
  '...0000000000...',
  '..0hhhhhhhhhh0..',
  '.0h0000000000h0.',
  '.0h0hhhhhhhh0h0.',
  '.0h0h0eeee0h0h0.',
  '.0h0h0eeee0h0h0.',
  '.0h0hhhhhhhh0h0.',
  '.0h0000000000h0.',
  '..0hhhhhhhhhh0..',
  '...0000000000...',
  '................',
]);

/// Plan 131 D.1: the one "no photo" tile — a sunken dither backdrop with a
/// grey silhouette icon. Fills its parent; size it with the parent box.
class PixelPhotoPlaceholder extends StatelessWidget {
  const PixelPhotoPlaceholder({
    super.key,
    this.icon = pixelPhotoCameraArt,
    this.iconBox = 32,
    this.semanticLabel = 'No photo',
  });

  final PixelArt icon;
  final double iconBox;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      image: true,
      child: ExcludeSemantics(
        child: DitherBackground(
          top: PixelPalette.paperDim,
          bottom: PixelPalette.mist,
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                var box = iconBox;
                if (constraints.hasBoundedHeight) {
                  box = box.clamp(8.0, constraints.maxHeight * 0.6);
                }
                if (constraints.hasBoundedWidth) {
                  box = box.clamp(8.0, constraints.maxWidth * 0.6);
                }
                return PixelIconFit(icon, box: box, silhouette: true);
              },
            ),
          ),
        ),
      ),
    );
  }
}
