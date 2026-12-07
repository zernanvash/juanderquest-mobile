import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'generated/pixel_palette.g.dart';
import 'pixel_art.dart';
import 'pixel_controls.dart';
import 'pixel_text_3d.dart';

/// Visual frame variant for [PixelItemSlot].
enum PixelItemSlotStyle {
  /// Warm carved wood socket (matches JuanDerQuest's wood/parchment palette).
  /// Upgrades to gold corner brackets when [PixelItemSlot.filled] is true.
  wood,

  /// Recessed dark stone socket for locked / uncollected slots.
  stone,
}

/// Reusable RPG item / badge holder with a stepped pixel bevelled frame,
/// recessed inner well, and exact 1:1 shape-matched 2-tone silhouette when empty.
class PixelItemSlot extends StatefulWidget {
  const PixelItemSlot({
    super.key,
    required this.icon,
    this.size = 60,
    this.filled = false,
    this.style = PixelItemSlotStyle.wood,
    this.showAddBadge = false,
    this.iconBox,
    this.overlay,
    this.onTap,
    this.semanticLabel,
  });

  final PixelArt icon;
  final double size;
  final bool filled;
  final PixelItemSlotStyle style;
  final bool showAddBadge;
  final double? iconBox;
  final Widget? overlay;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  State<PixelItemSlot> createState() => _PixelItemSlotState();
}

class _PixelItemSlotState extends State<PixelItemSlot> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final dim = widget.size;
    final artBox = widget.iconBox ?? (dim * 0.52).clamp(16.0, 36.0);
    final isDarkWell = !widget.filled && widget.style == PixelItemSlotStyle.stone;
    final outlineColor = isDarkWell
        ? PixelPalette.paper.withValues(alpha: 0.42)
        : PixelPalette.stone;
    final fillColor = isDarkWell
        ? PixelPalette.ink.withValues(alpha: 0.28)
        : PixelPalette.paperDim;

    Widget slot = SizedBox.square(
      dimension: dim,
      child: CustomPaint(
        painter: _PixelItemSlotPainter(
          filled: widget.filled,
          style: widget.style,
          pressed: _down,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.translate(
              offset: Offset(0, _down ? 1 : 0),
              child: PixelIconFit(
                widget.icon,
                box: artBox,
                silhouette: !widget.filled,
                outlineColor: outlineColor,
                fillColor: fillColor,
              ),
            ),
            if (widget.overlay != null) widget.overlay!,
            if (widget.showAddBadge && !widget.filled)
              Positioned(
                right: 4,
                bottom: 4,
                child: _AddPip(),
              ),
          ],
        ),
      ),
    );

    if (widget.onTap != null) {
      slot = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          setState(() => _down = false);
          pixelTick(context);
          widget.onTap!();
        },
        child: slot,
      );
    }

    if (widget.semanticLabel != null) {
      return Semantics(
        button: widget.onTap != null,
        label: widget.semanticLabel,
        child: ExcludeSemantics(child: slot),
      );
    }
    return slot;
  }
}

class _AddPip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: PixelPalette.sun,
        border: Border.all(color: PixelPalette.ink, width: 1.5),
      ),
      child: const Center(
        child: Text(
          '+',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: 10,
            height: 1.0,
            fontWeight: FontWeight.w900,
            color: PixelPalette.ink,
          ),
        ),
      ),
    );
  }
}

class _PixelItemSlotPainter extends CustomPainter {
  const _PixelItemSlotPainter({
    required this.filled,
    required this.style,
    required this.pressed,
  });

  final bool filled;
  final PixelItemSlotStyle style;
  final bool pressed;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    final u = math.max(2.0, (size.shortestSide / 24.0).floorToDouble());
    final w = size.width;
    final h = size.height;

    final Color rimBody;
    final Color rimLight;
    final Color rimDark;
    final Color wellFill;
    final Color wellShadow;
    final Color wellHighlight;

    if (filled) {
      rimBody = PixelPalette.woodMid;
      rimLight = PixelPalette.woodLight;
      rimDark = PixelPalette.woodDeep;
      wellFill = PixelPalette.cream;
      wellShadow = PixelPalette.sunLight;
      wellHighlight = PixelPalette.white;
    } else if (style == PixelItemSlotStyle.stone) {
      rimBody = PixelPalette.slate;
      rimLight = PixelPalette.stone;
      rimDark = PixelPalette.ink;
      wellFill = PixelPalette.woodNight;
      wellShadow = PixelPalette.ink;
      wellHighlight = PixelPalette.slate;
    } else {
      rimBody = PixelPalette.wood;
      rimLight = PixelPalette.woodMid;
      rimDark = PixelPalette.woodDeep;
      wellFill = PixelPalette.parchment;
      wellShadow = PixelPalette.woodLight.withValues(alpha: 0.45);
      wellHighlight = PixelPalette.paper;
    }

    // 1. Stepped notched outer ink border (leaves 1-unit notches at all 4 corners).
    p.color = PixelPalette.ink;
    canvas.drawRect(Rect.fromLTWH(u, 0, w - 2 * u, h), p);
    canvas.drawRect(Rect.fromLTWH(0, u, w, h - 2 * u), p);

    // 2. Carved bevelled rim inside the ink outline.
    final rimInset = u;
    p.color = rimBody;
    canvas.drawRect(
      Rect.fromLTWH(rimInset, rimInset, w - 2 * rimInset, h - 2 * rimInset),
      p,
    );

    // Top & left rim highlight (inverted slightly when pressed).
    p.color = pressed ? rimDark : rimLight;
    canvas.drawRect(Rect.fromLTWH(rimInset, rimInset, w - 2 * rimInset, u), p);
    canvas.drawRect(Rect.fromLTWH(rimInset, rimInset, u, h - 2 * rimInset), p);

    // Bottom & right rim bevel shadow.
    p.color = pressed ? rimLight : rimDark;
    canvas.drawRect(
      Rect.fromLTWH(rimInset, h - 2 * u, w - 2 * rimInset, u),
      p,
    );
    canvas.drawRect(
      Rect.fromLTWH(w - 2 * u, rimInset, u, h - 2 * rimInset),
      p,
    );

    // 3. Ornate gold corner brackets when filled (equipped / earned).
    if (filled) {
      void drawCorner(double x, double y, int dx, int dy) {
        p.color = PixelPalette.gold;
        canvas.drawRect(Rect.fromLTWH(x, y, 2 * u, 2 * u), p);
        p.color = PixelPalette.sun;
        canvas.drawRect(
          Rect.fromLTWH(
            dx > 0 ? x : x + u,
            dy > 0 ? y : y + u,
            u,
            u,
          ),
          p,
        );
      }

      drawCorner(u, u, 1, 1);
      drawCorner(w - 3 * u, u, -1, 1);
      drawCorner(u, h - 3 * u, 1, -1);
      drawCorner(w - 3 * u, h - 3 * u, -1, -1);
    }

    // 4. Inner socket frame hairline + recessed well.
    final well = 3 * u;
    final wellW = math.max(0.0, w - 2 * well);
    final wellH = math.max(0.0, h - 2 * well);
    if (wellW <= 0 || wellH <= 0) return;

    p.color = PixelPalette.ink;
    canvas.drawRect(
      Rect.fromLTWH(well - u * 0.5, well - u * 0.5, wellW + u, wellH + u),
      p,
    );

    p.color = wellFill;
    canvas.drawRect(Rect.fromLTWH(well, well, wellW, wellH), p);

    // Recessed inner top/left shadow + bottom/right highlight (socket depth).
    p.color = wellShadow;
    canvas.drawRect(Rect.fromLTWH(well, well, wellW, u), p);
    canvas.drawRect(Rect.fromLTWH(well, well, u, wellH), p);

    p.color = wellHighlight;
    canvas.drawRect(Rect.fromLTWH(well, well + wellH - u * 0.5, wellW, u * 0.5), p);
    canvas.drawRect(Rect.fromLTWH(well + wellW - u * 0.5, well, u * 0.5, wellH), p);
  }

  @override
  bool shouldRepaint(_PixelItemSlotPainter old) =>
      old.filled != filled || old.style != style || old.pressed != pressed;
}
