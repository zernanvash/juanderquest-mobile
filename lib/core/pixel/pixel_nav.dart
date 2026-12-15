import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'generated/pixel_palette.g.dart';
import 'pixel_art.dart';
import 'pixel_box.dart';
import 'pixel_controls.dart';
import 'pixel_frame.dart';
import 'pixel_grid.dart';
import 'pixel_rpg.dart';
import 'pixel_text_3d.dart';
import 'pixel_text.dart';

class PixelHotbarItem {
  const PixelHotbarItem({
    required this.label,
    this.icon,
    this.pressedIcon,
    this.badge,
  });

  final String label;
  final PixelArt? icon;
  final PixelArt? pressedIcon;
  final String? badge;
}

class PixelHotbar extends StatefulWidget {
  const PixelHotbar({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
    this.center,
  });

  final List<PixelHotbarItem> items;

  /// Selected item, or -1 when the page has no tab (e.g. the Map).
  final int index;
  final ValueChanged<int> onTap;

  /// Optional widget in the middle of the bar (the MENU button).
  final Widget? center;

  @override
  State<PixelHotbar> createState() => _PixelHotbarState();
}

class _PixelHotbarState extends State<PixelHotbar> {
  int? _pressed;

  /// v0.3 (owner 2026-11-16: "i like the nav bar from pixel lab, but keep the
  /// vanilla text as labels"): a pale bar under a 1-pixel wood line; icons
  /// at a whole-pixel scale, the selected one lifted; plain text labels.
  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final n = widget.items.length;
    final half = widget.center == null ? n : (n + 1) ~/ 2;
    // Owner 2026-11-17: the art border rides on top of the bar, over the
    // page, so the bar keeps its height and taps reach the page.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          color: PixelPalette.parchment,
          padding:
              EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                    grid.px(1), grid.px(2), grid.px(1), grid.px(2)),
                child: Row(
                  // Centre, so the MENU button sits in the middle of the bar's
                  // height, not on its bottom (owner 2026-11-17).
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    for (var i = 0; i < n; i++) ...[
                      if (i == half && widget.center != null)
                        Expanded(child: Center(child: widget.center)),
                      Expanded(child: _slot(context, grid, i)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: FractionalTranslation(
            translation: Offset(0, -1),
            child: IgnorePointer(
              child: PixelFrameStrip(key: ValueKey('pixel_hotbar_border')),
            ),
          ),
        ),
      ],
    );
  }

  Widget _slot(BuildContext context, PixelGrid grid, int i) {
    final item = widget.items[i];
    final selected = i == widget.index;
    final pressed = _pressed == i;
    final icon =
        pressed && item.pressedIcon != null ? item.pressedIcon! : item.icon;
    final numeric = item.badge == null ? null : int.tryParse(item.badge!);
    final badgeText = numeric != null && numeric > 9 ? '9+' : item.badge;
    final badgeSemantics = item.badge == null
        ? ''
        : item.badge == '!'
            ? 'new'
            : numeric != null
                ? '$numeric new'
                : item.badge!;
    final semanticsLabel =
        item.badge == null ? item.label : '${item.label}, $badgeSemantics';
    final lift = selected ? -grid.px(1) : (pressed ? grid.unit : 0.0);
    return Semantics(
      selected: selected,
      button: true,
      label: semanticsLabel,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = i),
          onTapCancel: () => setState(() => _pressed = null),
          onTapUp: (_) {
            setState(() => _pressed = null);
            if (!selected) pixelTick(context, sfx: 'tab');
            widget.onTap(i);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (icon != null)
                  Transform.translate(
                    offset: Offset(0, lift),
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        // Plan 75k: the active tab's icon breathes.
                        PixelIdleBob(
                          enabled: selected,
                          child: PixelIconFit(icon, box: 30),
                        ),
                        if (badgeText != null)
                          Positioned(
                            top: -2,
                            right: -6,
                            child: _Badge(
                              text: badgeText,
                              alert: item.badge != '!',
                            ),
                          ),
                      ],
                    ),
                  ),
                SizedBox(height: grid.unit),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    softWrap: false,
                    style: PixelType.labelSmall(
                      context,
                      color:
                          selected ? PixelPalette.greenDark : PixelPalette.slate,
                    ).copyWith(fontWeight: selected ? FontWeight.w700 : null),
                  ),
                ),
                // Plan 137 WP3: wider contrasting active marker (24 dp) so the
                // selected destination stays unmistakable even without colour.
                Container(
                  key: selected ? ValueKey('hotbar_active_marker_$i') : null,
                  margin: EdgeInsets.only(top: grid.unit),
                  width: 24,
                  height: grid.px(1.5).clamp(3.0, 6.0),
                  decoration: selected
                      ? const BoxDecoration(
                          color: PixelPalette.greenDark,
                          border: Border(
                            top: BorderSide(
                              color: PixelPalette.sun,
                              width: 1,
                            ),
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The MENU button in the middle of the bottom bar: quiet paper with a gold
/// accent when closed so the active tab stays primary, and solid raised gold
/// when open as CLOSE (Plan 137 WP3).
class PixelMenuButton extends StatefulWidget {
  const PixelMenuButton({
    super.key,
    required this.open,
    required this.onPressed,
    this.label = 'Menu',
    this.closeLabel = 'Close',
    this.focusNode,
  });

  final bool open;
  final VoidCallback onPressed;
  final String label;
  final String closeLabel;
  final FocusNode? focusNode;

  @override
  State<PixelMenuButton> createState() => _PixelMenuButtonState();
}

class _PixelMenuButtonState extends State<PixelMenuButton> {
  bool _down = false;
  bool _focused = false;

  static const _openStyle = PixelBoxStyle(
    fill: PixelPalette.sun,
    highlight: PixelPalette.sunLight,
    shade: PixelPalette.amber,
    corner: 2,
    shadowPx: 1,
  );

  static const _closedStyle = PixelBoxStyle(
    fill: PixelPalette.paper,
    highlight: PixelPalette.paper,
    shade: PixelPalette.paperDim,
    outline: PixelPalette.woodDeep,
    corner: 2,
    shadowPx: 0,
    bevel: false,
  );

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final text = widget.open ? widget.closeLabel : widget.label;
    final style = widget.open
        ? _openStyle
        : (_down ? _closedStyle.copyWith(fill: PixelPalette.paperDim) : _closedStyle);
    return Semantics(
      button: true,
      expanded: widget.open,
      label: widget.open ? 'Close menu' : 'Open menu',
      child: ExcludeSemantics(
        child: FocusableActionDetector(
          focusNode: widget.focusNode,
          onShowFocusHighlight: (v) => setState(() => _focused = v),
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                pixelTick(context, sfx: widget.open ? 'back' : 'sheet_open');
                widget.onPressed();
                return null;
              },
            ),
          },
          child: GestureDetector(
            key: const ValueKey('hotbar_menu_button'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _down = true),
            onTapCancel: () => setState(() => _down = false),
            onTapUp: (_) {
              setState(() => _down = false);
              pixelTick(context, sfx: widget.open ? 'back' : 'sheet_open');
              widget.onPressed();
            },
            child: Transform.translate(
              // Sits slightly above the bar when open; calmer when closed.
              offset: Offset(0, widget.open ? -grid.px(3) : -grid.px(1.5)),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: _focused
                      ? Border.all(color: PixelPalette.ink, width: 2)
                      : null,
                ),
                child: SizedBox.square(
                  dimension: 58,
                  child: PixelPanel(
                    style: style,
                    pressed: _down && widget.open,
                    textured: false,
                    padding: 1,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (!widget.open)
                          Container(
                            width: 20,
                            height: 3,
                            margin: const EdgeInsets.only(bottom: 3),
                            color: PixelPalette.sun,
                          ),
                        PixelIconFit(
                          widget.open ? _closeIcon : _menuIcon,
                          box: 20,
                        ),
                        SizedBox(height: grid.unit),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            text,
                            maxLines: 1,
                            style: PixelType.labelSmall(
                              context,
                              color: PixelPalette.ink,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _menuIcon = PixelArt('pixelMenu', [
  '00000000',
  '00000000',
  '........',
  '00000000',
  '00000000',
  '........',
  '00000000',
  '00000000',
]);

const _closeIcon = PixelArt('pixelClose', [
  '00....00',
  '000..000',
  '.000000.',
  '..0000..',
  '..0000..',
  '.000000.',
  '000..000',
  '00....00',
]);

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.alert});

  final String text;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    return PixelPanel(
      style: (alert ? PixelBoxStyle.red : PixelBoxStyle.gold)
          .copyWith(corner: 2, shadowPx: 0),
      padding: 0,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: grid.px(1)),
        child: Text(
          text,
          style: PixelType.labelSmall(
            context,
            color: alert ? PixelPalette.white : PixelPalette.ink,
          ),
        ),
      ),
    );
  }
}

const _backIcon = PixelArt('pixelBack', [
  '..0....',
  '.00....',
  '0000000',
  '.00....',
  '..0....',
]);

class PixelAppBar extends StatelessWidget {
  const PixelAppBar({
    super.key,
    required this.title,
    this.onBack,
    this.actions = const [],
    this.isTab = false,
    this.titleWidget,
  });

  /// Height for screens that put the bar in a `PreferredSize`: the bar's
  /// 56 px plus the art border.
  static double heightOf(BuildContext context) =>
      56 + PixelGrid.of(context).px(PixelFrameSkin.bamboo.edge);

  final String title;

  /// Replaces the lettered [title] (Home shows the logo, owner 2026-11-16);
  /// [title] stays the semantic label.
  final Widget? titleWidget;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final bool isTab;

  static const _tabPaths = {
    '/',
    '/dashboard',
    '/explore',
    '/map',
    '/shop',
    '/profile',
  };

  bool _isMainTab(BuildContext context) {
    if (isTab) return true;
    // Screens pushed with Navigator.push (QR scanner, Suki and merchant
    // sub-pages) are never tabs. Asking go_router there can spin forever
    // inside GoRouterState.of (go_router 14.8.1) and freeze the app (ANR).
    if (ModalRoute.of(context)?.settings is! Page<Object?>) return false;
    try {
      final route = GoRouterState.of(context);
      final path = route.uri.path;
      final normalized = path.length > 1 && path.endsWith('/')
          ? path.substring(0, path.length - 1)
          : path;
      if (_tabPaths.contains(normalized)) {
        if (normalized == '/profile' &&
            route.pathParameters['username'] != null) {
          return false;
        }
        return true;
      }
    } catch (_) {}
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final canPop = Navigator.of(context).canPop();
    final isMain = _isMainTab(context);

    final VoidCallback? effectiveBack = isMain
        ? null
        : (canPop
            ? (onBack ?? () => Navigator.of(context).maybePop())
            : () {
                try {
                  context.go('/dashboard');
                } catch (_) {
                  (onBack ?? () => Navigator.of(context).maybePop())();
                }
              });

    // Owner 2026-11-17: the top bar is dark green, with the art border
    // under it. When a screen gives the bar a fixed height (a
    // `PreferredSize`, see [PixelAppBar.heightOf]) the row shrinks to fit,
    // as it did before the border; elsewhere it takes its natural height.
    final bar = Container(
      color: PixelPalette.greenDark,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            grid.px(2),
            grid.px(2),
            grid.px(2),
            grid.px(2),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                if (effectiveBack != null) ...[
                  PixelIconButton(
                    key: const ValueKey('pixel_app_bar_back'),
                    icon: _backIcon,
                    semanticLabel: 'Back',
                    style: PixelBoxStyle.parchment,
                    iconHeight: 24,
                    onPressed: effectiveBack,
                  ),
                  SizedBox(width: grid.px(2)),
                ],
                Expanded(
                  // v0.3: short titles are banded lettering; long ones
                  // (destination or quest names) stay readable body text.
                  // Owner 2026-11-16: one fixed title size; long titles
                  // (place or quest names) stay body text.
                  child: titleWidget != null
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: Semantics(
                            header: true,
                            label: title,
                            child: ExcludeSemantics(child: titleWidget!),
                          ),
                        )
                      : title.length <= 14
                          ? Align(
                              alignment: Alignment.centerLeft,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: PixelText3D(
                                  title,
                                  size: 12,
                                  depth: 1,
                                  colors: PixelText3DColors.cream,
                                  textAlign: TextAlign.left,
                                ),
                              ),
                            )
                          : ShadowText(
                              title,
                              style: PixelType.title(context,
                                  color: PixelPalette.paper),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                ),
                for (final action in actions) ...[
                  SizedBox(width: grid.px(1)),
                  action,
                ],
              ],
            ),
          ),
        ),
      ),
    );
    const border = PixelFrameStrip(
      key: ValueKey('pixel_app_bar_border'),
      piece: 'edge-bottom',
    );
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (constraints.hasBoundedHeight) Flexible(child: bar) else bar,
          border,
        ],
      ),
    );
  }
}

Route<T> pixelRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final stepped = (animation.value * 8).ceil() / 8;
            return Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: stepped < 1
                        ? PixelPalette.ink
                        : PixelPalette.ink.withValues(alpha: 0),
                  ),
                ),
                ClipRect(
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: stepped,
                    child: child,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
