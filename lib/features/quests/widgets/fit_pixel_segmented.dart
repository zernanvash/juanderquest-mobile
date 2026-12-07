import 'package:flutter/material.dart';

import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_text.dart';

/// Plan 131: a [PixelSegmented] that never cuts a label off. When every
/// label fits on one line it is one segmented row; on narrow phones with
/// large text each choice gets its own full-width row (Plan 93a).
///
/// [itemKeys], when given, keys each choice so tests and tutorials can find
/// them.
class FitPixelSegmented extends StatelessWidget {
  const FitPixelSegmented({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
    this.itemKeys,
  });

  final List<String> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final List<Key>? itemKeys;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final style = PixelType.labelSmall(context);
        final scaler = MediaQuery.textScalerOf(context);
        final gap = PixelGrid.of(context).px(1);
        final each =
            (constraints.maxWidth - gap * (items.length - 1)) / items.length;
        final fits = items.every((label) {
          final painter = TextPainter(
            text: TextSpan(text: label, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          // 12 px: the segment's border and padding.
          return painter.width + 12 <= each;
        });
        if (fits && itemKeys == null) {
          return PixelSegmented(
            items: items,
            selectedIndex: selectedIndex,
            onChanged: onChanged,
          );
        }
        Widget single(int i) => KeyedSubtree(
              key: itemKeys?[i],
              child: PixelSegmented(
                items: [items[i]],
                selectedIndex: i == selectedIndex ? 0 : -1,
                onChanged: (_) => onChanged(i),
              ),
            );
        if (fits) {
          // Keyed choices side by side: one-item segments in a row.
          return Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                Expanded(child: single(i)),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) SizedBox(height: gap),
              single(i),
            ],
          ],
        );
      },
    );
  }
}
