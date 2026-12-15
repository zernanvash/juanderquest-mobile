import 'package:flutter/widgets.dart';

import '../../../app/open_route.dart';
import '../../../core/pixel/generated/designer_art.g.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_art.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/pixel/pixel_text_3d.dart';
import '../pixel/home_pixel_art.dart';

class _CommandTileSpec {
  const _CommandTileSpec({
    required this.key,
    required this.label,
    required this.icon,
    this.badge,
    this.badgeLive = false,
    this.route,
    this.onTap,
  });

  final Key key;
  final String label;
  final PixelArt icon;
  final String? badge;
  final bool badgeLive;
  final String? route;
  final VoidCallback? onTap;
}

/// Concept B Band 2: Top 4x2 Super-App Icon Matrix (switches to 2x4 when
/// text scale >= 1.4 or available width < 280 dp).
class HomeCommandGrid extends StatefulWidget {
  const HomeCommandGrid({
    super.key,
    this.nearbyQuizCount = 0,
    this.voteLive = false,
    this.onOpenQuizzes,
    this.onNavigate,
  });

  final int nearbyQuizCount;
  final bool voteLive;
  final VoidCallback? onOpenQuizzes;
  final ValueChanged<String>? onNavigate;

  @override
  State<HomeCommandGrid> createState() => _HomeCommandGridState();
}

class _HomeCommandGridState extends State<HomeCommandGrid> {
  void _openRoute(BuildContext context, String route) {
    if (widget.onNavigate != null) {
      widget.onNavigate!(route);
    } else {
      openRoute(context, route);
    }
  }

  void _open(BuildContext context, _CommandTileSpec item) {
    if (item.onTap != null) {
      item.onTap!();
    } else if (item.route != null) {
      _openRoute(context, item.route!);
    }
  }

  List<_CommandTileSpec> _tiles(BuildContext context) {
    return <_CommandTileSpec>[
      // Team review v0.3.10: no "0 active · 0 saved" line on the button.
      const _CommandTileSpec(
        key: ValueKey('home_menu_quests'),
        label: 'QUESTS',
        icon: DesignerArt.questMarker,
        route: '/quests',
      ),
      const _CommandTileSpec(
        key: ValueKey('home_tile_merchants'),
        label: 'MERCHANTS',
        icon: DesignerArt.salakot,
        // /affiliate forwards to the account's merchant page (Plan 95).
        route: '/affiliate',
      ),
      _CommandTileSpec(
        key: const ValueKey('home_tile_vote'),
        label: 'VOTE',
        icon: DesignerArt.juanChoice,
        badge: widget.voteLive ? 'LIVE' : 'SOON',
        badgeLive: widget.voteLive,
        route: '/choice',
      ),
      const _CommandTileSpec(
        key: ValueKey('home_tile_plaza'),
        label: 'PLAZA',
        icon: DesignerArt.plazaTrophy,
        route: '/plaza',
      ),
      _CommandTileSpec(
        key: const ValueKey('home_tile_quizzes'),
        label: 'QUIZZES',
        icon: DesignerArt.questionMark,
        onTap: widget.onOpenQuizzes,
      ),
      const _CommandTileSpec(
        key: ValueKey('home_tile_add_spot'),
        // Team review v0.3.10: "change '+ spot' to 'post'".
        label: 'POST',
        icon: DesignerArt.spotMarker,
        badge: '+XP',
        route: '/map/add-spot',
      ),
      // Owner 2026-11-16: Map and Saved swapped places (Saved is now on
      // Explore's bar, the Map here).
      const _CommandTileSpec(
        key: ValueKey('home_tile_map'),
        label: 'MAP',
        icon: DesignerArt.navMap,
        route: '/map',
      ),
      // Owner 2026-11-16: the Almanac replaces HISTORY (proof history
      // stays in Settings -> My submissions).
      const _CommandTileSpec(
        key: ValueKey('home_tile_almanac'),
        label: 'ALMANAC',
        icon: HomePixelArt.calendar,
        route: '/almanac',
      ),
      // Plan 107: collect a Suki Card visit at a partner shop's counter.
      const _CommandTileSpec(
        key: ValueKey('home_tile_suki'),
        label: 'SCAN SUKI',
        icon: HomePixelArt.stampCheck,
        route: '/suki?scan=1',
      ),
    ];
  }

  // Plan 131 B.3: the arcade is a full-width featured tile under the grid
  // (it sat alone on a fourth row) with its own game-pad icon.
  static const _arcade = _CommandTileSpec(
    key: ValueKey('home_tile_arcade'),
    label: 'PRACTICE GAMES',
    icon: HomePixelArt.gamepad,
    route: '/arcade',
  );

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final tiles = _tiles(context);

    return KeyedSubtree(
      key: const ValueKey('home_command_grid'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // Plan 107: nine tiles sit as 3x3 rather than 4+4+1.
              final cols = (constraints.maxWidth < 280 || textScale >= 1.4)
                  ? 2
                  : (tiles.length % 4 == 0 ? 4 : 3);
              // A short last row stretches its tiles across the full width,
              // so no tile is ever left alone beside empty slots.
              final rows = <Widget>[];
              for (var i = 0; i < tiles.length; i += cols) {
                final slice = tiles.sublist(
                  i,
                  (i + cols > tiles.length) ? tiles.length : i + cols,
                );
                rows.add(
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i + cols < tiles.length ? 8 : 0,
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var c = 0; c < slice.length; c++) ...[
                            if (c > 0) const SizedBox(width: 5),
                            Expanded(
                              child: _MenuIconTile(
                                spec: slice[c],
                                onPressed: () => _open(context, slice[c]),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }
              rows.add(const SizedBox(height: 8));
              rows.add(_MenuIconTile(
                spec: _arcade,
                wide: true,
                onPressed: () => _open(context, _arcade),
              ));
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rows,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MenuIconTile extends StatefulWidget {
  const _MenuIconTile({
    required this.spec,
    required this.onPressed,
    this.wide = false,
  });

  final _CommandTileSpec spec;
  final VoidCallback onPressed;

  /// Full-width featured tile: icon beside the label.
  final bool wide;

  @override
  State<_MenuIconTile> createState() => _MenuIconTileState();
}

class _MenuIconTileState extends State<_MenuIconTile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final tileBody = Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Center(
              child: Padding(
                padding: EdgeInsets.only(top: spec.badge != null ? 10 : 0),
                child: Flex(
                  direction: widget.wide ? Axis.horizontal : Axis.vertical,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Owner 2026-11-16 picked "menu A": icons fill the
                    // box at a whole-pixel scale (sharp, same size).
                    PixelIconFit(spec.icon, box: 36),
                    const SizedBox(height: 4, width: 8),
                    Flexible(
                      fit: FlexFit.loose,
                      child: Text(
                        spec.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: PixelType.small(context, color: PixelPalette.ink)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (spec.badge != null)
              Positioned(
                top: 0,
                right: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  color: spec.badgeLive ? PixelPalette.red : PixelPalette.sun,
                  child: Text(
                    spec.badge!,
                    style: PixelType.small(
                      context,
                      color: spec.badgeLive
                          ? PixelPalette.white
                          : PixelPalette.ink,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    // Plan 137 WP3 (owner trial): the 9 command tiles are un-boxed flat
    // surfaces inside the single-border menu sheet, tinting on press. The wide
    // Practice Games row keeps a quiet single-outline paper frame.
    final surface = widget.wide
        ? PixelPanel(
            style: _down
                ? PixelBoxStyle.quietPaper.copyWith(fill: PixelPalette.paperDim)
                : PixelBoxStyle.quietPaper,
            padding: 0,
            textured: false,
            child: tileBody,
          )
        : ColoredBox(
            color: _down
                ? PixelPalette.paperDim
                : PixelPalette.parchment.withValues(alpha: 0),
            child: tileBody,
          );

    return Semantics(
      button: true,
      label: spec.badge == null ? spec.label : '${spec.label}, ${spec.badge}',
      child: ExcludeSemantics(
        child: GestureDetector(
          key: spec.key,
          onTap: widget.onPressed,
          onTapDown: (_) => setState(() => _down = true),
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          behavior: HitTestBehavior.opaque,
          child: surface,
        ),
      ),
    );
  }
}
