import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../auth/models/user_model.dart';
import '../../settings/home_town.dart';
import '../../shop/models/cosmetic_item.dart';
import '../widgets/cosmetic_avatar.dart';
import '../widgets/profile_banner.dart';

/// The four equipped look slots the Dressing Room previews.
class DressingLook {
  const DressingLook({this.banner, this.frame, this.title, this.nameColor});

  final CosmeticItem? banner;
  final CosmeticItem? frame;
  final CosmeticItem? title;
  final CosmeticItem? nameColor;
}

Color? cosmeticHexColor(dynamic hex) {
  if (hex is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)) {
    return null;
  }
  return Color(int.parse(hex.substring(1), radix: 16) | 0xff000000);
}

/// Plan 131 B.1: the live passport preview (banner, circular avatar with
/// its frame, name in its colour, title, home town). Updates as soon as a
/// slot is equipped.
class DressingRoomHero extends ConsumerWidget {
  const DressingRoomHero({super.key, required this.user, required this.look});

  final UserModel? user;
  final DressingLook look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid = PixelGrid.of(context);
    final name = (user?.displayName.trim().isNotEmpty ?? false)
        ? user!.displayName.trim()
        : 'Traveler';
    final title =
        look.title?.asset['text']?.toString() ?? user?.explorer?.title ?? '';
    final town = ref.watch(homeTownProvider).valueOrNull?.town;
    final color = cosmeticHexColor(look.nameColor?.asset['color']);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: PixelPalette.woodDeep, width: 3),
      ),
      child: ClipRect(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 136),
          child: Stack(
            children: [
              Positioned.fill(
                child: ProfileBanner(
                  key: const ValueKey('appearance_hero_banner'),
                  asset: look.banner?.asset,
                  seed: look.banner?.seed,
                  animate: true,
                  forceMotion: true,
                  height: null,
                ),
              ),
              // Legibility scrim behind the name.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        PixelPalette.ink.withValues(alpha: 0),
                        PixelPalette.ink.withValues(alpha: 0.72),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                    grid.px(2), grid.px(10), grid.px(2), grid.px(2)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    CosmeticAvatar(
                      key: const ValueKey('appearance_hero_avatar'),
                      name: name,
                      imageUrl: user?.avatarUrl,
                      frame: look.frame?.asset,
                      size: 56,
                    ),
                    SizedBox(width: grid.px(2)),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            key: const ValueKey('appearance_hero_name'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: PixelType.title(context,
                                color: color ?? PixelPalette.paper),
                          ),
                          if (title.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            PixelPanel(
                              key: const ValueKey('appearance_hero_title'),
                              style: PixelBoxStyle.gold,
                              padding: 1,
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PixelType.small(context,
                                    color: PixelPalette.woodDeep),
                              ),
                            ),
                          ],
                          const SizedBox(height: 2),
                          Text(
                            town ??
                                tr(context,
                                    en: 'Home town not set',
                                    tl: 'Walang sariling bayan'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PixelType.small(context,
                                color: PixelPalette.cream),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A shape-matched preview of one cosmetic (or the default look when
/// [item] is null): 56×36 banner, 40×40 ring, 56×28 ribbon, 40×40 "Aa".
class CosmeticSwatch extends StatelessWidget {
  const CosmeticSwatch({super.key, required this.kind, this.item});

  final String kind;
  final CosmeticItem? item;

  @override
  Widget build(BuildContext context) {
    final asset = item?.asset;
    final Widget child;
    switch (kind) {
      case 'banner':
        child = SizedBox(
          width: 56,
          height: 36,
          child: ProfileBanner(asset: asset, seed: item?.seed, height: 36),
        );
      case 'frame':
        child = SizedBox(
          width: 40,
          height: 40,
          child: FittedBox(
            child: CosmeticAvatar(name: 'J', frame: asset, size: 28),
          ),
        );
      case 'title':
        child = Container(
          width: 56,
          height: 28,
          alignment: Alignment.center,
          color: item == null ? PixelPalette.paperDim : PixelPalette.sunLight,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              asset?['text']?.toString() ?? '—',
              maxLines: 1,
              style: PixelType.small(context, color: PixelPalette.woodDeep),
            ),
          ),
        );
      default:
        child = Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          color: PixelPalette.ink,
          child: Text(
            'Aa',
            style: PixelType.title(context,
                color: cosmeticHexColor(asset?['color']) ?? PixelPalette.paper),
          ),
        );
    }
    return DecoratedBox(
      decoration:
          BoxDecoration(border: Border.all(color: PixelPalette.ink, width: 1)),
      child: child,
    );
  }
}

/// The swatch picker inside the "Choose …" sheet. "None" stays plain text.
class CosmeticSwatchGrid extends StatelessWidget {
  const CosmeticSwatchGrid({
    super.key,
    required this.kind,
    required this.owned,
    required this.selected,
    required this.onPick,
    required this.onPickNone,
  });

  final String kind;
  final List<CosmeticItem> owned;
  final CosmeticItem? selected;
  final ValueChanged<CosmeticItem> onPick;
  final VoidCallback onPickNone;

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          selected: selected == null,
          child: GestureDetector(
            key: const ValueKey('appearance_pick_none'),
            behavior: HitTestBehavior.opaque,
            onTap: onPickNone,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                child: Text(
                  selected == null
                      ? tr(context, en: 'None (in use)', tl: 'Wala (gamit)')
                      : tr(context, en: 'None', tl: 'Wala'),
                  textAlign: TextAlign.center,
                  style: PixelType.body(
                    context,
                    color: selected == null
                        ? PixelPalette.ink
                        : PixelPalette.slate,
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: grid.px(1)),
        Wrap(
          spacing: grid.px(2),
          runSpacing: grid.px(2),
          children: [
            for (final item in owned)
              _SwatchTile(
                key: ValueKey('appearance_pick_${item.id}'),
                kind: kind,
                item: item,
                selected: selected?.id == item.id,
                onTap: () => onPick(item),
              ),
          ],
        ),
      ],
    );
  }
}

class _SwatchTile extends StatelessWidget {
  const _SwatchTile({
    super.key,
    required this.kind,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final String kind;
  final CosmeticItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: item.name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 88,
          child: PixelPanel(
            style: selected ? PixelBoxStyle.gold : PixelBoxStyle.parchment,
            padding: 1,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CosmeticSwatch(kind: kind, item: item),
                const SizedBox(height: 4),
                ExcludeSemantics(
                  child: Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: PixelType.small(context, color: PixelPalette.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One Dressing Room row: optional leading, label over value, trailing
/// action. On a narrow screen or with large text the action drops under the
/// text (right-aligned) so nothing is squeezed.
class DressingInfoRow extends StatelessWidget {
  const DressingInfoRow({
    super.key,
    required this.label,
    required this.value,
    required this.action,
    this.leading,
    this.valueLines = 2,
  });

  final String label;
  final String value;
  final Widget action;
  final Widget? leading;
  final int valueLines;

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PixelType.title(context)),
        Text(
          value,
          maxLines: valueLines,
          overflow: TextOverflow.ellipsis,
          style: PixelType.body(context, color: PixelPalette.slate),
        ),
      ],
    );
    final head = Row(
      children: [
        if (leading != null) ...[
          leading!,
          SizedBox(width: grid.px(2)),
        ],
        Expanded(child: texts),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 340 || textScale >= 1.3;
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      head,
                      const SizedBox(height: 4),
                      Align(alignment: Alignment.centerRight, child: action),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: head),
                      SizedBox(width: grid.px(1)),
                      action,
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class DressingDivider extends StatelessWidget {
  const DressingDivider({super.key});

  @override
  Widget build(BuildContext context) => Container(
      height: PixelGrid.of(context).unit, color: PixelPalette.paperDim);
}
