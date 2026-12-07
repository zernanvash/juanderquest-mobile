import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/pixel/generated/designer_art.g.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_art.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_text.dart';

class SafetyDisclaimerSheet extends StatelessWidget {
  static const String prefsKey = 'nav_safety_acknowledged';
  static const _storage = FlutterSecureStorage();

  /// Visible for testing to mock safety acceptance in unit tests.
  static bool? testAcknowledgedOverride;

  const SafetyDisclaimerSheet({super.key});

  static Future<bool> ensureSafetyAcknowledged(BuildContext context) async {
    if (testAcknowledgedOverride != null) {
      return testAcknowledgedOverride!;
    }

    try {
      final value = await _storage.read(key: prefsKey).timeout(
            const Duration(milliseconds: 500),
            onTimeout: () => null,
          );
      if (value == 'true') {
        return true;
      }
    } catch (_) {
      // In testing or environments without secure storage, proceed.
    }

    if (!context.mounted) return false;

    final agreed = await showPixelSheet<bool>(
      context: context,
      builder: (context) => const SafetyDisclaimerSheet(),
    );

    if (agreed == true) {
      try {
        await _storage.write(key: prefsKey, value: 'true');
      } catch (_) {}
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final reduce = MediaQuery.disableAnimationsOf(context);
    // The pixel sheet frame (Plan 131) draws the surface, trim and safe area.
    return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: PixelPalette.wood,
              padding: EdgeInsets.symmetric(
                horizontal: grid.px(2),
                vertical: grid.px(1.5),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 32,
                    height: 48,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: reduce
                          ? PixelSprite(DesignerArt.juanIdle.frames.first,
                              scale: 2)
                          : const PixelAnimation(DesignerArt.juanIdle,
                              scale: 2),
                    ),
                  ),
                  SizedBox(width: grid.px(1.5)),
                  Expanded(
                    child: Text(
                      'SAFETY FIRST',
                      style: PixelType.title(
                        context,
                        color: PixelPalette.paper,
                      ),
                    ),
                  ),
                  PixelIconButton(
                    key: const ValueKey('nav_safety_close'),
                    icon: pixelCloseArt,
                    semanticLabel: 'Close',
                    iconHeight: 18,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(grid.px(3)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Let a passenger handle the phone while driving. Keep your eyes on the road.',
                    style:
                        PixelType.body(context, color: PixelPalette.woodDeep),
                  ),
                  SizedBox(height: grid.px(3)),
                  PixelButton(
                    key: const ValueKey('nav_safety_agree'),
                    label: 'I UNDERSTAND · START',
                    variant: PixelButtonVariant.primary,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ],
              ),
            ),
          ],
    );
  }
}
