import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/pixel/generated/designer_art.g.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_art.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/pixel/pixel_text_3d.dart';
import '../../navigation/widgets/route_map_thumbnail.dart';
import '../models/vlog_manifest.dart';

class _HudPalette {
  const _HudPalette({
    required this.bg,
    required this.border,
    required this.highlight,
    required this.shadow,
    required this.rivet,
    required this.badgeBg,
    required this.badgeFg,
    required this.titleFg,
    required this.subFg,
    required this.routePrimary,
    required this.routeGlow,
    required this.cornerAccent,
  });

  final Color bg;
  final Color border;
  final Color highlight;
  final Color shadow;
  final Color rivet;
  final Color badgeBg;
  final Color badgeFg;
  final Color titleFg;
  final Color subFg;
  final Color routePrimary;
  final Color routeGlow;
  final Color cornerAccent;

  static _HudPalette of(VlogFrameStyle style) => switch (style) {
        VlogFrameStyle.defaultFrame => _HudPalette(
            bg: PixelPalette.paper.withValues(alpha: 0.94),
            border: PixelPalette.ink,
            highlight: PixelPalette.white,
            shadow: PixelPalette.paperDim,
            rivet: PixelPalette.sun,
            badgeBg: PixelPalette.sun,
            badgeFg: PixelPalette.ink,
            titleFg: PixelPalette.ink,
            subFg: PixelPalette.slate,
            routePrimary: PixelPalette.greenLight,
            routeGlow: PixelPalette.sun,
            cornerAccent: PixelPalette.cream,
          ),
        VlogFrameStyle.bamboo => _HudPalette(
            bg: PixelPalette.greenDeep.withValues(alpha: 0.94),
            border: PixelPalette.greenLight,
            highlight: PixelPalette.greenMid,
            shadow: PixelPalette.ink,
            rivet: PixelPalette.greenLight,
            badgeBg: PixelPalette.greenLight,
            badgeFg: PixelPalette.greenDeep,
            titleFg: PixelPalette.paper,
            subFg: PixelPalette.greenLight,
            routePrimary: PixelPalette.greenLight,
            routeGlow: PixelPalette.sun,
            cornerAccent: PixelPalette.greenLight,
          ),
        VlogFrameStyle.hiyasGold => _HudPalette(
            bg: PixelPalette.woodDeep.withValues(alpha: 0.95),
            border: PixelPalette.sun,
            highlight: PixelPalette.sunLight,
            shadow: PixelPalette.ink,
            rivet: PixelPalette.sun,
            badgeBg: PixelPalette.sun,
            badgeFg: PixelPalette.ink,
            titleFg: PixelPalette.cream,
            subFg: PixelPalette.sunLight,
            routePrimary: PixelPalette.sun,
            routeGlow: PixelPalette.cream,
            cornerAccent: PixelPalette.sun,
          ),
        VlogFrameStyle.woodSign => _HudPalette(
            bg: PixelPalette.wood.withValues(alpha: 0.95),
            border: PixelPalette.woodLight,
            highlight: PixelPalette.woodMid,
            shadow: PixelPalette.woodDeep,
            rivet: PixelPalette.amber,
            badgeBg: PixelPalette.parchment,
            badgeFg: PixelPalette.woodDeep,
            titleFg: PixelPalette.paper,
            subFg: PixelPalette.cream,
            routePrimary: PixelPalette.sunLight,
            routeGlow: PixelPalette.amber,
            cornerAccent: PixelPalette.woodLight,
          ),
      };
}

/// Complete JuanDerQuest signature Vlog HUD overlay rendered identically in the
/// Studio preview, burned onto exported 720×1280 MP4 clips, and echoed live in
/// the full-screen recorder.
///
/// Combines:
/// 1. Subtle handcrafted pixel corner/edge art tailored to [frameStyle]
/// 2. Top-left `JUANDERQUEST · JUANLOG` brand stamp for instant discoverability
/// 3. Top-right racing-game / Strava pixel GPS route minimap tracker
/// 4. Handcrafted notched-corner lower-third telemetry plate + progress pips
class PixelVlogFrameOverlay extends StatelessWidget {
  const PixelVlogFrameOverlay({
    super.key,
    required this.frameStyle,
    required this.badgeText,
    required this.title,
    required this.subtitle,
    this.routeCoords = const [],
    this.stopCoords = const [],
    this.currentStep = 1,
    this.totalSteps = 1,
    this.totalKm = 0,
    this.isCustom = false,
    this.showBrandTag = true,
    this.showRouteTracker = true,
    this.showLowerThird = true,
    this.showDomainTag = true,
    this.topInset = 12,
    this.bottomInset = 14,
  });

  final VlogFrameStyle frameStyle;
  final String badgeText;
  final String title;
  final String subtitle;
  final List<double> routeCoords;
  final List<double> stopCoords;
  final int currentStep;
  final int totalSteps;
  final double totalKm;
  final bool isCustom;
  final bool showBrandTag;
  final bool showRouteTracker;
  final bool showLowerThird;
  final bool showDomainTag;
  final double topInset;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0;
        final h = constraints.maxHeight.isFinite ? constraints.maxHeight : 640.0;
        // Scale cleanly from the canonical 360×640 export canvas when shown in
        // compact Studio previews so WYSIWYG proportions stay razor-sharp.
        if (w < 290 && h > 0) {
          final virtualH = (360.0 * (h / w)).clamp(480.0, 760.0);
          return FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(
              width: 360.0,
              height: virtualH,
              child: _buildCanvas(context),
            ),
          );
        }
        return _buildCanvas(context);
      },
    );
  }

  Widget _buildCanvas(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Subtle perimeter pixel corner brackets & edge reticle ticks
        IgnorePointer(
          child: CustomPaint(
            key: const ValueKey('vlog_hud_edge_frame'),
            painter: _PixelHudEdgePainter(frameStyle: frameStyle),
          ),
        ),

        // Top-left signature JUANDERQUEST brand stamp
        if (showBrandTag)
          Positioned(
            top: topInset,
            left: 12,
            child: PixelVlogBrandTag(frameStyle: frameStyle),
          ),

        // Top-right racing-game / Strava pixel GPS route tracker
        if (showRouteTracker)
          Positioned(
            top: topInset,
            right: 12,
            child: PixelVlogRouteTracker(
              frameStyle: frameStyle,
              routeCoords: routeCoords,
              stopCoords: stopCoords,
              currentStep: currentStep,
              totalSteps: totalSteps,
              totalKm: totalKm,
              isCustom: isCustom,
            ),
          ),

        // Bottom handcrafted lower-third plate + domain mark
        if (showLowerThird)
          Positioned(
            left: 14,
            right: 14,
            bottom: bottomInset,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PixelVlogLowerThird(
                  frameStyle: frameStyle,
                  badgeText: badgeText,
                  title: title,
                  subtitle: subtitle,
                  currentStep: currentStep,
                  totalSteps: totalSteps,
                ),
                if (showDomainTag) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      color: PixelPalette.ink.withValues(alpha: 0.68),
                      child: const Text(
                        'JUANDERQUEST.APP',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontFamily: 'Silkscreen',
                          fontSize: 8.5,
                          letterSpacing: 0.6,
                          color: PixelPalette.sunLight,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Signature top-left brand pill so shared JuanLog videos are immediately
/// recognizable and searchable as JuanDerQuest.
class PixelVlogBrandTag extends StatelessWidget {
  const PixelVlogBrandTag({
    super.key,
    required this.frameStyle,
  });

  final VlogFrameStyle frameStyle;

  @override
  Widget build(BuildContext context) {
    final c = _HudPalette.of(frameStyle);
    return CustomPaint(
      key: const ValueKey('vlog_hud_brand_tag'),
      painter: _PixelNotchedBoxPainter(
        fill: PixelPalette.ink.withValues(alpha: 0.78),
        border: c.cornerAccent.withValues(alpha: 0.9),
        rivet: c.rivet,
      ),
      child: const Padding(
        padding: EdgeInsets.fromLTRB(7, 5, 9, 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelIconFit(DesignerArt.salakot, box: 16),
            SizedBox(width: 6),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'JUANDERQUEST',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontFamily: 'Silkscreen',
                    fontSize: 9.5,
                    height: 1.05,
                    letterSpacing: 0.5,
                    color: PixelPalette.paper,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 1),
                Text(
                  'JUANLOG · PH',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontFamily: 'Silkscreen',
                    fontSize: 7.5,
                    height: 1.05,
                    letterSpacing: 0.4,
                    color: PixelPalette.sun,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Racing-game / Strava inspired pixel GPS route minimap.
///
/// Renders the real normalized GPS polyline + stops when [routeCoords] are
/// provided, or a stylized pixel checkpoint route ribbon for Custom JuanLogs.
class PixelVlogRouteTracker extends StatelessWidget {
  const PixelVlogRouteTracker({
    super.key,
    required this.frameStyle,
    this.routeCoords = const [],
    this.stopCoords = const [],
    this.currentStep = 1,
    this.totalSteps = 1,
    this.totalKm = 0,
    this.isCustom = false,
    this.width = 86,
    this.height = 92,
  });

  final VlogFrameStyle frameStyle;
  final List<double> routeCoords;
  final List<double> stopCoords;
  final int currentStep;
  final int totalSteps;
  final double totalKm;
  final bool isCustom;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = _HudPalette.of(frameStyle);
    final hasRealRoute = routeCoords.length >= 4;
    final safeTotal = totalSteps > 0 ? totalSteps : math.max(currentStep, 1);
    final safeStep = currentStep.clamp(1, safeTotal);
    final metricText = totalKm > 0
        ? '${totalKm.toStringAsFixed(1)}KM'
        : '$safeStep/$safeTotal';
    final modeTag = hasRealRoute ? 'GPS' : (isCustom ? 'LOG' : 'TRL');

    return SizedBox(
      key: const ValueKey('vlog_hud_route_tracker'),
      width: width,
      height: height,
      child: CustomPaint(
        painter: _PixelNotchedBoxPainter(
          fill: PixelPalette.ink.withValues(alpha: 0.74),
          border: c.cornerAccent.withValues(alpha: 0.85),
          rivet: c.rivet,
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _PixelRouteTrackerPainter(
                        routeCoords: routeCoords,
                        stopCoords: stopCoords,
                        currentStep: safeStep,
                        totalSteps: safeTotal,
                        routePrimary: c.routePrimary,
                        routeGlow: c.routeGlow,
                      ),
                    ),
                    // Crisp North compass pip
                    const Positioned(
                      top: 1,
                      left: 2,
                      child: Text(
                        'N',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontFamily: 'Silkscreen',
                          fontSize: 7.5,
                          height: 1.0,
                          color: PixelPalette.sunLight,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                height: 1,
                color: c.cornerAccent.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      metricText,
                      textScaler: TextScaler.noScaling,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Silkscreen',
                        fontSize: 8,
                        height: 1.05,
                        color: PixelPalette.paper,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                    color: hasRealRoute
                        ? PixelPalette.greenBright
                        : PixelPalette.gold,
                    child: Text(
                      modeTag,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        fontFamily: 'Silkscreen',
                        fontSize: 7,
                        height: 1.0,
                        color: PixelPalette.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 2.5D handcrafted notched-corner Pixel HUD lower-third plate rendered live in
/// the viewfinder, in the Studio preview, and burned onto exported MP4 clips.
class PixelVlogLowerThird extends StatelessWidget {
  final VlogFrameStyle frameStyle;
  final String badgeText;
  final String title;
  final String subtitle;
  final int currentStep;
  final int totalSteps;

  const PixelVlogLowerThird({
    super.key,
    required this.frameStyle,
    required this.badgeText,
    required this.title,
    required this.subtitle,
    this.currentStep = 0,
    this.totalSteps = 0,
  });

  @override
  Widget build(BuildContext context) {
    final c = _HudPalette.of(frameStyle);
    final pipCount = totalSteps > 1 ? totalSteps.clamp(2, 8) : 0;
    final filledPips = pipCount > 0
        ? ((currentStep / math.max(totalSteps, 1)) * pipCount)
            .ceil()
            .clamp(1, pipCount)
        : 0;

    Widget buildPlate() => CustomPaint(
          painter: _PixelPlatePainter(palette: c),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 78),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 4),
                          decoration: BoxDecoration(
                            color: c.badgeBg,
                            border:
                                Border.all(color: PixelPalette.ink, width: 2),
                          ),
                          child: Text(
                            badgeText,
                            maxLines: 1,
                            style: PixelType.small(context, color: c.badgeFg)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PixelType.body(context, color: c.titleFg)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            subtitle.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PixelType.small(context, color: c.subFg),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (pipCount > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (var i = 0; i < pipCount; i++) ...[
                        Expanded(
                          child: Container(
                            height: 4,
                            color: i < filledPips
                                ? c.rivet
                                : c.border.withValues(alpha: 0.25),
                          ),
                        ),
                        if (i < pipCount - 1) const SizedBox(width: 3),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 280.0;
        if (w < 220) {
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: SizedBox(width: 240, child: buildPlate()),
          );
        }
        return buildPlate();
      },
    );
  }
}

/// Subtle handcrafted pixel edge framing (4 corner L-brackets + style motifs +
/// mid-edge reticle ticks) that gives every JuanLog frame a distinctive RPG cam
/// identity without covering the center of the footage.
class _PixelHudEdgePainter extends CustomPainter {
  const _PixelHudEdgePainter({required this.frameStyle});

  final VlogFrameStyle frameStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = _HudPalette.of(frameStyle);
    final w = size.width;
    final h = size.height;
    final u = (size.shortestSide / 120.0).clamp(2.0, 3.5).floorToDouble();
    final m = u * 2.5; // outer inset from video edge
    final arm = u * 9.0; // corner bracket arm length

    final ink = Paint()
      ..isAntiAlias = false
      ..color = PixelPalette.ink.withValues(alpha: 0.72);
    final accent = Paint()
      ..isAntiAlias = false
      ..color = c.cornerAccent.withValues(alpha: 0.88);
    final rivet = Paint()
      ..isAntiAlias = false
      ..color = c.rivet;
    final hairline = Paint()
      ..isAntiAlias = false
      ..color = c.cornerAccent.withValues(alpha: 0.26);

    void drawCorner(double x, double y, int sx, int sy) {
      // sx: +1 left, -1 right; sy: +1 top, -1 bottom
      final hx = sx > 0 ? x : x - arm;
      final vy = sy > 0 ? y : y - arm;
      final bx = sx > 0 ? x : x - u;
      final by = sy > 0 ? y : y - u;

      // Dark stepped ink backing for outdoor legibility
      canvas.drawRect(
        Rect.fromLTWH(hx - u * 0.5, by - u * 0.5, arm + u, u * 2),
        ink,
      );
      canvas.drawRect(
        Rect.fromLTWH(bx - u * 0.5, vy - u * 0.5, u * 2, arm + u),
        ink,
      );

      // Main corner bracket arm
      canvas.drawRect(Rect.fromLTWH(hx, by, arm, u), accent);
      canvas.drawRect(Rect.fromLTWH(bx, vy, u, arm), accent);

      // Style-specific pixel craft motif inside the corner
      switch (frameStyle) {
        case VlogFrameStyle.defaultFrame:
          // Viewfinder corner rivet pixel
          canvas.drawRect(
            Rect.fromLTWH(bx + sx * u * 1.5, by + sy * u * 1.5, u, u),
            rivet,
          );
          break;
        case VlogFrameStyle.bamboo:
          // Bamboo node segments along arms
          canvas.drawRect(
            Rect.fromLTWH(bx + sx * u * 4, by - u * 0.5, u, u * 2),
            ink,
          );
          canvas.drawRect(
            Rect.fromLTWH(bx - u * 0.5, by + sy * u * 4, u * 2, u),
            ink,
          );
          canvas.drawRect(
            Rect.fromLTWH(bx + sx * u * 1.5, by + sy * u * 1.5, u, u),
            rivet,
          );
          break;
        case VlogFrameStyle.hiyasGold:
          // Ornate double-stepped gold filigree inner L + glint diamond
          final innerArm = u * 4.5;
          final ihx = sx > 0 ? x + u * 2 : x - u * 2 - innerArm;
          final ivy = sy > 0 ? y + u * 2 : y - u * 2 - innerArm;
          final ibx = sx > 0 ? x + u * 2 : x - u * 3;
          final iby = sy > 0 ? y + u * 2 : y - u * 3;
          canvas.drawRect(Rect.fromLTWH(ihx, iby, innerArm, u), rivet);
          canvas.drawRect(Rect.fromLTWH(ibx, ivy, u, innerArm), rivet);
          canvas.drawRect(
            Rect.fromLTWH(bx + sx * u * 0.5, by + sy * u * 0.5, u, u),
            Paint()
              ..isAntiAlias = false
              ..color = PixelPalette.cream,
          );
          break;
        case VlogFrameStyle.woodSign:
          // Carved wood corner brace + brass nail pixel
          canvas.drawRect(
            Rect.fromLTWH(
                sx > 0 ? x + u : x - u * 3, sy > 0 ? y + u : y - u * 3, u * 2, u * 2),
            Paint()
              ..isAntiAlias = false
              ..color = PixelPalette.wood.withValues(alpha: 0.9),
          );
          canvas.drawRect(
            Rect.fromLTWH(bx + sx * u * 1.5, by + sy * u * 1.5, u, u),
            rivet,
          );
          break;
      }
    }

    drawCorner(m, m, 1, 1);
    drawCorner(w - m, m, -1, 1);
    drawCorner(m, h - m, 1, -1);
    drawCorner(w - m, h - m, -1, -1);

    // Subtle mid-left & mid-right viewfinder reticle ticks
    final midY = (h * 0.5).floorToDouble();
    canvas.drawRect(Rect.fromLTWH(m, midY - u, u * 2.5, u), hairline);
    canvas.drawRect(Rect.fromLTWH(m, midY + u, u * 1.5, u), hairline);
    canvas.drawRect(
        Rect.fromLTWH(w - m - u * 2.5, midY - u, u * 2.5, u), hairline);
    canvas.drawRect(
        Rect.fromLTWH(w - m - u * 1.5, midY + u, u * 1.5, u), hairline);
  }

  @override
  bool shouldRepaint(_PixelHudEdgePainter old) =>
      old.frameStyle != frameStyle;
}

/// Stepped notched-corner translucent pixel container (for Brand Tag & Radar).
class _PixelNotchedBoxPainter extends CustomPainter {
  const _PixelNotchedBoxPainter({
    required this.fill,
    required this.border,
    required this.rivet,
  });

  final Color fill;
  final Color border;
  final Color rivet;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    const u = 2.0;
    final w = size.width;
    final h = size.height;

    // Stepped border leaving 1-unit corner notches
    p.color = border;
    canvas.drawRect(Rect.fromLTWH(u, 0, w - 2 * u, h), p);
    canvas.drawRect(Rect.fromLTWH(0, u, w, h - 2 * u), p);

    // Translucent dark-glass interior
    p.color = fill;
    canvas.drawRect(Rect.fromLTWH(u, u, w - 2 * u, h - 2 * u), p);

    // Subtle corner accent pixels
    p.color = rivet;
    canvas.drawRect(const Rect.fromLTWH(u, u, u, u), p);
    canvas.drawRect(Rect.fromLTWH(w - 2 * u, u, u, u), p);
    canvas.drawRect(Rect.fromLTWH(u, h - 2 * u, u, u), p);
    canvas.drawRect(Rect.fromLTWH(w - 2 * u, h - 2 * u, u, u), p);
  }

  @override
  bool shouldRepaint(_PixelNotchedBoxPainter old) =>
      old.fill != fill || old.border != border || old.rivet != rivet;
}

/// Handcrafted stepped notched-corner lower-third nameplate with bevels & rivets.
class _PixelPlatePainter extends CustomPainter {
  const _PixelPlatePainter({required this.palette});

  final _HudPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    const u = 2.0;
    final w = size.width;
    final h = size.height;

    // Crisp pixel drop shadow
    p.color = PixelPalette.ink.withValues(alpha: 0.78);
    canvas.drawRect(Rect.fromLTWH(u + 3, 3, w - 2 * u, h), p);
    canvas.drawRect(Rect.fromLTWH(3, u + 3, w, h - 2 * u), p);

    // Outer stepped border
    p.color = palette.border;
    canvas.drawRect(Rect.fromLTWH(u, 0, w - 2 * u, h), p);
    canvas.drawRect(Rect.fromLTWH(0, u, w, h - 2 * u), p);

    // Main plate body
    p.color = palette.bg;
    canvas.drawRect(Rect.fromLTWH(u, u, w - 2 * u, h - 2 * u), p);

    // Subtle top bevel highlight + bottom bevel shadow
    p.color = palette.highlight.withValues(alpha: 0.55);
    canvas.drawRect(Rect.fromLTWH(u * 2, u, w - 4 * u, u), p);
    p.color = palette.shadow.withValues(alpha: 0.55);
    canvas.drawRect(Rect.fromLTWH(u * 2, h - 2 * u, w - 4 * u, u), p);

    // 4 corner rivets
    p.color = palette.rivet;
    canvas.drawRect(const Rect.fromLTWH(u * 1.5, u * 1.5, u, u), p);
    canvas.drawRect(Rect.fromLTWH(w - u * 2.5, u * 1.5, u, u), p);
    canvas.drawRect(Rect.fromLTWH(u * 1.5, h - u * 2.5, u, u), p);
    canvas.drawRect(Rect.fromLTWH(w - u * 2.5, h - u * 2.5, u, u), p);
  }

  @override
  bool shouldRepaint(_PixelPlatePainter old) => old.palette != palette;
}

/// Draws a Strava / racing-game style GPS minimap (real polyline when available,
/// or stylized pixel checkpoint path for custom logs).
class _PixelRouteTrackerPainter extends CustomPainter {
  const _PixelRouteTrackerPainter({
    required this.routeCoords,
    required this.stopCoords,
    required this.currentStep,
    required this.totalSteps,
    required this.routePrimary,
    required this.routeGlow,
  });

  final List<double> routeCoords;
  final List<double> stopCoords;
  final int currentStep;
  final int totalSteps;
  final Color routePrimary;
  final Color routeGlow;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 4 || h <= 4) return;

    // 1. Subtle 4×4 pixel radar grid
    final gridPaint = Paint()
      ..isAntiAlias = false
      ..color = PixelPalette.paper.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final gx = (w * i / 4).floorToDouble();
      final gy = (h * i / 4).floorToDouble();
      canvas.drawLine(Offset(gx, 2), Offset(gx, h - 2), gridPaint);
      canvas.drawLine(Offset(2, gy), Offset(w - 2, gy), gridPaint);
    }

    const pad = 10.0;
    final plotW = math.max(8.0, w - pad * 2);
    final plotH = math.max(8.0, h - pad * 2);

    final List<Offset> trackPoints = [];
    final List<Offset> nodePoints = [];

    if (routeCoords.length >= 4) {
      // Real GPS polyline normalized with cos(lat) aspect correction
      var minX = double.infinity;
      var maxX = -double.infinity;
      var minY = double.infinity;
      var maxY = -double.infinity;
      for (var i = 0; i + 1 < routeCoords.length; i += 2) {
        minX = math.min(minX, routeCoords[i]);
        maxX = math.max(maxX, routeCoords[i]);
        minY = math.min(minY, routeCoords[i + 1]);
        maxY = math.max(maxY, routeCoords[i + 1]);
      }
      final midLat = (minY + maxY) / 2;
      final cosLat = math.cos(midLat * math.pi / 180).clamp(0.2, 1.0);
      final spanX = math.max((maxX - minX) * cosLat, 0.002);
      final spanY = math.max(maxY - minY, 0.002);
      final scale = math.min(plotW / spanX, plotH / spanY);
      final cx = (minX + maxX) / 2;
      final cy = (minY + maxY) / 2;

      Offset toCanvas(double lng, double lat) => Offset(
            (w / 2 + (lng - cx) * cosLat * scale).roundToDouble(),
            (h / 2 - (lat - cy) * scale).roundToDouble(),
          );

      // Decimate smoothly for crisp pixel track
      final totalPairs = routeCoords.length ~/ 2;
      final stride = math.max(1, totalPairs ~/ 28);
      for (var i = 0; i < totalPairs; i += stride) {
        trackPoints.add(toCanvas(routeCoords[i * 2], routeCoords[i * 2 + 1]));
      }
      final lastIdx = (totalPairs - 1) * 2;
      trackPoints.add(toCanvas(routeCoords[lastIdx], routeCoords[lastIdx + 1]));

      if (stopCoords.length >= 2) {
        for (var i = 0; i + 1 < stopCoords.length; i += 2) {
          nodePoints.add(toCanvas(stopCoords[i], stopCoords[i + 1]));
        }
      }
    } else {
      // Stylized racing-game S-curve checkpoint path for Custom JuanLogs
      final count = totalSteps.clamp(2, 6);
      const template = <Offset>[
        Offset(0.18, 0.84),
        Offset(0.76, 0.72),
        Offset(0.26, 0.50),
        Offset(0.78, 0.32),
        Offset(0.32, 0.16),
        Offset(0.76, 0.14),
      ];
      for (var i = 0; i < count; i++) {
        final t = template[i];
        final pt = Offset(
          (pad + t.dx * plotW).roundToDouble(),
          (pad + t.dy * plotH).roundToDouble(),
        );
        trackPoints.add(pt);
        nodePoints.add(pt);
      }
    }

    if (trackPoints.length < 2) return;

    // 2. Build route Path
    final path = Path()..moveTo(trackPoints.first.dx, trackPoints.first.dy);
    for (var i = 1; i < trackPoints.length; i++) {
      path.lineTo(trackPoints[i].dx, trackPoints[i].dy);
    }

    // Dark ink casing
    canvas.drawPath(
      path,
      Paint()
        ..isAntiAlias = false
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.square
        ..strokeJoin = StrokeJoin.miter
        ..color = PixelPalette.ink,
    );

    // Primary Strava/racing route glow
    canvas.drawPath(
      path,
      Paint()
        ..isAntiAlias = false
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.square
        ..strokeJoin = StrokeJoin.miter
        ..color = routePrimary,
    );

    // Bright center core line
    canvas.drawPath(
      path,
      Paint()
        ..isAntiAlias = false
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = PixelPalette.white.withValues(alpha: 0.7),
    );

    // 3. Draw checkpoint nodes + glowing active racer beacon
    final activeIdx = nodePoints.isNotEmpty
        ? (currentStep - 1).clamp(0, nodePoints.length - 1)
        : -1;
    final p = Paint()..isAntiAlias = false;

    for (var i = 0; i < nodePoints.length; i++) {
      final pt = nodePoints[i];
      if (i == activeIdx) continue;
      final completed = i < activeIdx;
      p.color = PixelPalette.ink;
      canvas.drawRect(Rect.fromCenter(center: pt, width: 6, height: 6), p);
      p.color = completed ? routeGlow : PixelPalette.mist;
      canvas.drawRect(Rect.fromCenter(center: pt, width: 4, height: 4), p);
    }

    // Active stop/clip beacon (racing-game marker)
    final beacon = activeIdx >= 0
        ? nodePoints[activeIdx]
        : trackPoints[
            ((currentStep / math.max(totalSteps, 1)) * (trackPoints.length - 1))
                .round()
                .clamp(0, trackPoints.length - 1)];

    p.color = PixelPalette.ink;
    canvas.drawRect(Rect.fromCenter(center: beacon, width: 10, height: 10), p);
    p.color = PixelPalette.sun;
    canvas.drawRect(Rect.fromCenter(center: beacon, width: 8, height: 8), p);
    p.color = PixelPalette.red;
    canvas.drawRect(Rect.fromCenter(center: beacon, width: 4, height: 4), p);
  }

  @override
  bool shouldRepaint(_PixelRouteTrackerPainter old) =>
      old.routeCoords != routeCoords ||
      old.stopCoords != stopCoords ||
      old.currentStep != currentStep ||
      old.totalSteps != totalSteps ||
      old.routePrimary != routePrimary ||
      old.routeGlow != routeGlow;
}

/// 1.5-second Pixel Stop Card inserted whenever a traveler checked into a stop
/// without recording a video clip, keeping the full 1..N trail story intact.
class SkippedStopCard extends StatelessWidget {
  final int stopPosition;
  final int totalStops;
  final String spotName;
  final String municipality;
  final VlogFrameStyle frameStyle;
  final List<double> routeCoords;
  final List<double> stopCoords;

  const SkippedStopCard({
    super.key,
    required this.stopPosition,
    required this.totalStops,
    required this.spotName,
    required this.municipality,
    this.frameStyle = VlogFrameStyle.defaultFrame,
    this.routeCoords = const [],
    this.stopCoords = const [],
  });

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    return Container(
      color: PixelPalette.woodNight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: CustomPaint(
              painter: _PixelHudEdgePainter(frameStyle: frameStyle),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(grid.px(3)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PixelPanel(
                  style: frameStyle == VlogFrameStyle.hiyasGold
                      ? PixelBoxStyle.gold
                      : PixelBoxStyle.wood,
                  padding: 1,
                  child: Text(
                    'CHECKED IN · STOP $stopPosition OF $totalStops',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PixelType.small(
                      context,
                      color: frameStyle == VlogFrameStyle.hiyasGold
                          ? PixelPalette.ink
                          : PixelPalette.cream,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                SizedBox(height: grid.px(2)),
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: PixelPalette.parchment,
                      border: Border.fromBorderSide(
                        BorderSide(color: PixelPalette.ink, width: 2),
                      ),
                    ),
                    child: routeCoords.length >= 4
                        ? RouteMapThumbnail(
                            route: routeCoords,
                            stops: stopCoords,
                            border: false,
                          )
                        : Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const PixelSprite(DesignerArt.badgeVerified,
                                      scale: 3),
                                  SizedBox(height: grid.px(1)),
                                  Text(
                                    'STOP $stopPosition',
                                    style: PixelType.title(
                                      context,
                                      color: PixelPalette.woodDeep,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                ),
                SizedBox(height: grid.px(2)),
                PixelVlogLowerThird(
                  frameStyle: frameStyle,
                  badgeText: '$stopPosition/$totalStops',
                  title: spotName,
                  subtitle: municipality.isEmpty ? 'Pangasinan' : municipality,
                  currentStep: stopPosition,
                  totalSteps: totalStops,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 2.0-second Outro Passport Stamp Card appended to every Trail Vlog, featuring
/// JuanDerQuest branding and optional GPS route summary.
class OutroStampCard extends StatelessWidget {
  final String trailTitle;
  final int totalStops;
  final double totalKm;
  final int rewardPoints;
  final VlogFrameStyle frameStyle;
  final List<double> routeCoords;
  final List<double> stopCoords;

  const OutroStampCard({
    super.key,
    required this.trailTitle,
    required this.totalStops,
    required this.totalKm,
    this.rewardPoints = 0,
    this.frameStyle = VlogFrameStyle.defaultFrame,
    this.routeCoords = const [],
    this.stopCoords = const [],
  });

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final isCustom = totalStops <= 0;
    return Container(
      color: PixelPalette.woodDeep,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: CustomPaint(
              painter: _PixelHudEdgePainter(frameStyle: frameStyle),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(grid.px(3)),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: 268,
                  child: PixelPanel(
                    style: PixelBoxStyle.parchment,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            PixelSprite(
                                DesignerArt.juanIdle.frames.first,
                                scale: 2),
                            if (routeCoords.length >= 4) ...[
                              const SizedBox(width: 10),
                              PixelVlogRouteTracker(
                                frameStyle: frameStyle,
                                routeCoords: routeCoords,
                                stopCoords: stopCoords,
                                currentStep: math.max(totalStops, 1),
                                totalSteps: math.max(totalStops, 1),
                                totalKm: totalKm,
                                width: 76,
                                height: 76,
                              ),
                            ],
                          ],
                        ),
                        SizedBox(height: grid.px(1)),
                        Text(
                          isCustom ? 'JUANLOG COMPLETE!' : 'TRAIL COMPLETE!',
                          textAlign: TextAlign.center,
                          style: PixelType.title(
                              context, color: PixelPalette.greenDeep),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          trailTitle.toUpperCase(),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: PixelType.body(context, color: PixelPalette.ink)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (!isCustom) ...[
                          const SizedBox(height: 6),
                          Text(
                            '$totalStops STOPS · ${totalKm.toStringAsFixed(1)} KM',
                            textAlign: TextAlign.center,
                            style: PixelType.small(
                                context, color: PixelPalette.slate),
                          ),
                        ],
                        if (rewardPoints > 0) ...[
                          SizedBox(height: grid.px(1)),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: PixelPalette.sun,
                              border:
                                  Border.all(color: PixelPalette.ink, width: 2),
                            ),
                            child: Text(
                              '+$rewardPoints PTS',
                              style: PixelType.small(
                                context,
                                color: PixelPalette.ink,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          color: PixelPalette.greenDeep,
                          child: const Text(
                            'JUANDERQUEST · JUANDERQUEST.APP',
                            textScaler: TextScaler.noScaling,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Silkscreen',
                              fontSize: 8.5,
                              letterSpacing: 0.4,
                              color: PixelPalette.sunLight,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
