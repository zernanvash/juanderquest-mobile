import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'generated/pixel_palette.g.dart';
import 'pixel_art.dart';
import 'pixel_controls.dart';
import 'pixel_grid.dart';
import 'pixel_text.dart';

/// 8×8 pixel X used by dialog and sheet close buttons.
const pixelCloseArt = PixelArt('pixelSheetClose', [
  '00....00',
  '000..000',
  '.000000.',
  '..0000..',
  '..0000..',
  '.000000.',
  '000..000',
  '00....00',
]);

/// Height tiers for [showPixelSheet].
enum PixelSheetSize {
  /// Fits its content, up to 88% of the screen.
  compact,

  /// Up to 92% of the screen, at least [PixelSheetFrame.minHeightFactor].
  tall,

  /// Fixed at 94% of the screen (maps, long lists, editors).
  full,
}

/// The surface tone of a [showPixelSheet].
enum PixelSheetTone { light, dark }

/// The pixel bottom sheet (Plan 131 A.2). Every sheet is root-level,
/// scroll-controlled, inside the safe area, square, at most 560 dp wide,
/// lifted above the keyboard, with a sticky header (title + 48 dp close) and
/// an optional sticky [footer].
///
/// [builder] returns the body. It scrolls inside the sheet unless
/// [scrollBody] is false (pass false when the body has its own scroll view,
/// such as a `ListView` or a map, and give it bounded height via
/// [PixelSheetSize.tall]/[PixelSheetSize.full]).
///
/// [title] null hides the header row (the body draws its own).
Future<T?> showPixelSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String? title,
  String? subtitle,
  Widget? footer,
  PixelSheetSize size = PixelSheetSize.compact,
  PixelSheetTone tone = PixelSheetTone.light,
  bool scrollBody = true,
  bool showClose = true,
  bool isDismissible = true,
  bool enableDrag = true,
  double minHeightFactor = 0.62,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    barrierColor: PixelPalette.ink.withValues(alpha: 0.72),
    elevation: 0,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (sheetContext) => PixelSheetFrame(
      title: title,
      subtitle: subtitle,
      footer: footer,
      size: size,
      tone: tone,
      scrollBody: scrollBody,
      showClose: showClose,
      minHeightFactor: minHeightFactor,
      child: Builder(builder: builder),
    ),
  );
}

/// The surface [showPixelSheet] draws. Public so a sheet opened some other
/// way (or a test) can reuse the exact frame.
class PixelSheetFrame extends StatelessWidget {
  const PixelSheetFrame({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.footer,
    this.size = PixelSheetSize.compact,
    this.tone = PixelSheetTone.light,
    this.scrollBody = true,
    this.showClose = true,
    this.minHeightFactor = 0.62,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final Widget? footer;
  final PixelSheetSize size;
  final PixelSheetTone tone;
  final bool scrollBody;
  final bool showClose;
  final double minHeightFactor;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.pixel,
      child: Builder(builder: _buildThemed),
    );
  }

  Widget _buildThemed(BuildContext context) {
    final grid = PixelGrid.of(context);
    final media = MediaQuery.of(context);
    final insets = media.viewInsets.bottom;
    final available = math.max(0.0, media.size.height - insets);
    final dark = tone == PixelSheetTone.dark;
    final surface = dark ? PixelPalette.ink : PixelPalette.paper;
    final trim = dark ? PixelPalette.gold : PixelPalette.woodDeep;
    final textColor = dark ? PixelPalette.paper : PixelPalette.ink;

    final BoxConstraints constraints = switch (size) {
      PixelSheetSize.compact => BoxConstraints(maxHeight: available * 0.88),
      PixelSheetSize.tall => BoxConstraints(
          minHeight: math.min(available * minHeightFactor, available * 0.92),
          maxHeight: available * 0.92,
        ),
      PixelSheetSize.full => BoxConstraints.tightFor(height: available * 0.94),
    };

    final body = scrollBody
        ? SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: child,
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: child,
          );

    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      padding: EdgeInsets.only(bottom: insets),
      child: ConstrainedBox(
        constraints: constraints,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: surface,
            border: Border(top: BorderSide(color: trim, width: 3)),
          ),
          child: SafeArea(
            top: false,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: size == PixelSheetSize.full
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 0, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: PixelType.title(context,
                                      color: textColor),
                                ),
                                if (subtitle != null)
                                  Text(
                                    subtitle!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: PixelType.body(
                                      context,
                                      color: dark
                                          ? PixelPalette.paperDim
                                          : PixelPalette.slate,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (showClose)
                            PixelIconButton(
                              icon: pixelCloseArt,
                              semanticLabel: 'Close',
                              boxed: false,
                              iconHeight: 18,
                              onPressed: () => Navigator.of(context).maybePop(),
                            )
                          else
                            SizedBox(width: grid.px(2)),
                        ],
                      ),
                    )
                  else
                    const SizedBox(height: 12),
                  if (size == PixelSheetSize.full)
                    Expanded(child: body)
                  else
                    Flexible(child: body),
                  if (footer != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: footer,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
