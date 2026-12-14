import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/pixel/generated/designer_art.g.dart';
import '../../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../../core/pixel/pixel_box.dart';
import '../../../../core/pixel/pixel_controls.dart';
import '../../../../core/pixel/pixel_grid.dart';
import '../../../../core/pixel/pixel_text_3d.dart';
import '../../../../core/pixel/pixel_text.dart';
import '../../models/spot_model.dart';
import '../../providers/hidden_gem_provider.dart';

/// Plan 136 (Owner 2026-12-14): unified full-width Featured Hidden Gem
/// spotlight at the top of Explore. Driven by `hiddenGemProvider`'s top pick
/// (`featured_hidden_gem_v2`), falling back to [featured] only when highlights
/// are empty (e.g. offline/error).
class ExploreSpotlightRow extends ConsumerWidget {
  const ExploreSpotlightRow({super.key, this.featured});

  final SpotModel? featured;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid = PixelGrid.of(context);
    final gem = ref.watch(hiddenGemProvider).valueOrNull?.firstOrNull;
    final f = featured;

    if (gem == null && f == null) return const SizedBox.shrink();

    final Widget card;
    if (gem != null) {
      final targetSlug = gem.slug.isNotEmpty ? gem.slug : gem.id;
      final distanceCopy = gem.distanceKm != null
          ? ', ${gem.distanceKm!.toStringAsFixed(1)} kilometers away'
          : '';
      card = _UnifiedSpotlightCard(
        key: const ValueKey('explore_spotlight_unified'),
        badgeLabel: gem.badgeLabel,
        name: gem.name,
        town: gem.municipality,
        imageUrl: gem.imageUrl,
        reason: gem.reason,
        distanceKm: gem.distanceKm,
        hasActiveQuest: gem.hasActiveQuest,
        semantics:
            '${gem.badgeLabel}: ${gem.name}, ${gem.municipality}$distanceCopy. ${gem.reason}',
        onTap: () =>
            context.push('/explore/${Uri.encodeComponent(targetSlug)}'),
      );
    } else {
      final fallback = f!;
      card = _UnifiedSpotlightCard(
        key: const ValueKey('explore_spotlight_unified'),
        badgeLabel: 'FEATURED',
        name: fallback.name,
        town: fallback.municipality,
        imageUrl: fallback.imageUrl,
        reason: null,
        distanceKm: null,
        hasActiveQuest:
            fallback.questId != null && fallback.questId!.trim().isNotEmpty,
        semantics:
            'Featured destination: ${fallback.name}, in ${fallback.municipality}',
        onTap: () => context.push('/explore/${fallback.slug}', extra: fallback),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: grid.px(4)),
      child: card,
    );
  }
}

class _UnifiedSpotlightCard extends StatelessWidget {
  const _UnifiedSpotlightCard({
    super.key,
    required this.badgeLabel,
    required this.name,
    required this.town,
    required this.imageUrl,
    required this.reason,
    required this.distanceKm,
    required this.hasActiveQuest,
    required this.semantics,
    required this.onTap,
  });

  final String badgeLabel;
  final String name;
  final String town;
  final String? imageUrl;
  final String? reason;
  final double? distanceKm;
  final bool hasActiveQuest;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final rawUrl = imageUrl?.trim();
    final hasImage = rawUrl != null && rawUrl.isNotEmpty;
    final url = hasImage ? SpotModel.resolveImageUrl(rawUrl) : null;
    final trimmedReason = reason?.trim() ?? '';
    final locationParts = <String>[
      if (town.trim().isNotEmpty) town.trim(),
      if (distanceKm != null) '${distanceKm!.toStringAsFixed(1)} km',
    ];
    final locationLine = locationParts.join(' • ');

    return Semantics(
      button: true,
      label: semantics,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            pixelTick(context);
            onTap();
          },
          child: PixelPanel(
            style: PixelBoxStyle.darkWood.copyWith(shadowPx: 2),
            padding: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: grid.px(2),
                  runSpacing: grid.px(1),
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: PixelChip(
                        badgeLabel,
                        style: PixelBoxStyle.gold,
                        textColor: PixelPalette.ink,
                      ),
                    ),
                    if (hasActiveQuest)
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: PixelChip(
                          'QUEST',
                          style: PixelBoxStyle.green,
                          textColor: PixelPalette.white,
                        ),
                      ),
                  ],
                ),
                SizedBox(height: grid.px(2)),
                if (hasImage && url != null) ...[
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: PixelPalette.parchment,
                        width: grid.unit,
                      ),
                    ),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.network(
                        url,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, __, ___) => const _NoPhoto(),
                      ),
                    ),
                  ),
                  SizedBox(height: grid.px(2)),
                ],
                Text(
                  name,
                  maxLines: hasImage ? 2 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: PixelType.title(context, color: PixelPalette.paper),
                ),
                if (locationLine.isNotEmpty) ...[
                  SizedBox(height: grid.px(1)),
                  Text(
                    locationLine,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        PixelType.small(context, color: PixelPalette.sunLight),
                  ),
                ],
                if (trimmedReason.isNotEmpty) ...[
                  SizedBox(height: grid.px(1)),
                  Text(
                    trimmedReason,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        PixelType.small(context, color: PixelPalette.parchment),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) {
    // A photo that fails to load: a plain panel, no gradient.
    return const ColoredBox(
      color: PixelPalette.woodMid,
      child: Center(child: PixelIconFit(DesignerArt.gem, box: 36)),
    );
  }
}
