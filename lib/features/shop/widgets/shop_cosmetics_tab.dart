part of '../screens/shop_screen.dart';

// Plan 131 C.1: split out of shop_screen.dart.
extension _ShopCosmeticsTab on _ShopScreenState {
  Widget _cosmetics(
    BuildContext context,
    PixelGrid grid,
    CosmeticsState state,
    int points,
  ) {
    if (state.isLoading && state.items.isEmpty) {
      return const Center(child: PixelLoader(label: 'Loading shop'));
    }
    if (state.error != null && state.items.isEmpty) {
      return _errorPanel(context, grid, state.error!, () {
        ref.read(cosmeticsProvider.notifier).load();
      });
    }
    if (state.items.isEmpty) {
      return const PixelEmptyState(
        key: ValueKey('shop_cosmetics_empty'),
        icon: DesignerArt.gem,
        title: 'No cosmetics yet',
        message: 'Check back soon for new looks.',
      );
    }
    final live = _liveGrid ?? !MediaQuery.of(context).disableAnimations;
    final visibleItems =
        state.items.where((item) => item.kind == _filter).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: grid.px(1),
          runSpacing: grid.px(1),
          children: [
            for (final filter in _ShopScreenState._filters)
              _pill(
                context,
                grid,
                key: ValueKey('shop_filter_${filter.$1}'),
                label: filter.$2,
                active: _filter == filter.$1,
                onTap: () => _update(() => _filter = filter.$1),
              ),
          ],
        ),
        SizedBox(height: grid.px(2)),
        Row(
          children: [
            Expanded(
              child: Text(
                live ? 'Live animations: On' : 'Live animations: Off',
                style: PixelType.body(context),
              ),
            ),
            PixelSwitch(
              key: const ValueKey('shop_live_animations'),
              value: live,
              semanticLabel: 'Live animations',
              onChanged: (on) => _update(() => _liveGrid = on),
            ),
          ],
        ),
        SizedBox(height: grid.px(2)),
        // Plan 131 A.3.3: an empty filter shows an empty state, not a
        // blank box with "0".
        if (visibleItems.isEmpty)
          PixelEmptyState(
            key: ValueKey('shop_filter_empty_$_filter'),
            icon: DesignerArt.gem,
            title:
                'No ${_ShopScreenState._filters.firstWhere((f) => f.$1 == _filter).$2.toLowerCase()} yet',
            message: 'Check back soon for new looks.',
          )
        else
          PixelPanel(
            style: PixelBoxStyle.parchment,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PixelSectionTitle(
                  _ShopScreenState._filters
                      .firstWhere((f) => f.$1 == _filter)
                      .$2,
                  icon: DesignerArt.gem,
                  value: '${visibleItems.length}',
                  valueColor: PixelPalette.greenDark,
                ),
                SizedBox(height: grid.px(1)),
                for (var i = 0; i < visibleItems.length; i++) ...[
                  if (i > 0)
                    Container(height: grid.unit, color: PixelPalette.paperDim),
                  _cosmeticCard(context, grid, visibleItems[i], points, live),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _cosmeticCard(
    BuildContext context,
    PixelGrid grid,
    CosmeticItem item,
    int points,
    bool live,
  ) {
    final banner = item.kind == 'banner';
    final details = Padding(
      padding: EdgeInsets.symmetric(vertical: grid.px(2)),
      child: Row(
        children: [
          if (!banner) ...[
            _cosmeticSwatch(context, grid, item),
            SizedBox(width: grid.px(2)),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: PixelType.title(context)),
                SizedBox(height: grid.px(1)),
                Row(
                  children: [
                    if (item.rarity != 'common') ...[
                      const SizedBox.square(
                        dimension: 16,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: PixelSprite(DesignerArt.gem, scale: 1),
                        ),
                      ),
                      SizedBox(width: grid.px(1)),
                    ],
                    Expanded(
                      child: Text(
                        '${item.kind.replaceAll('_', ' ')} · ${item.rarity}',
                        style: PixelType.body(
                          context,
                          color: PixelPalette.slate,
                        ),
                      ),
                    ),
                  ],
                ),
                _priceView(
                  context,
                  item,
                  PixelType.numbers(
                    context,
                    color: item.owned
                        ? PixelPalette.greenDark
                        : PixelPalette.woodMid,
                  ),
                ),
              ],
            ),
          ),
          if (item.equipped)
            const PixelChip('Equipped',
                style: PixelBoxStyle.green, textColor: PixelPalette.white)
          else
            const PixelChip('PREVIEW >', style: PixelBoxStyle.parchment),
        ],
      ),
    );
    return GestureDetector(
      key: ValueKey('shop_cosmetic_${item.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _showCosmeticPreview(item, points),
      child: banner
          ? Padding(
              padding: EdgeInsets.only(top: grid.px(2)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: grid.px(52),
                    child: ClipRect(
                      child: ProfileBanner(
                        asset: item.asset,
                        seed: item.seed,
                        height: grid.px(52),
                        animate: live,
                        forceMotion: _liveGrid == true,
                        child: item.asset['style'] == 'procedural'
                            ? Align(
                                alignment: Alignment.bottomLeft,
                                child: Padding(
                                  padding: EdgeInsets.all(grid.px(1)),
                                  child: Text(
                                    'Procedural · animated',
                                    style: PixelType.small(
                                      context,
                                      color: PixelPalette.white,
                                    ),
                                  ),
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                  details,
                ],
              ),
            )
          : details,
    );
  }

  Widget _teasers(BuildContext context, PixelGrid grid, CosmeticsState state) {
    if (state.isLoading && state.teasers.isEmpty) {
      return const Center(child: PixelLoader(label: 'Loading teasers'));
    }
    if (state.teasers.isEmpty) {
      return const PixelEmptyState(
        key: ValueKey('shop_teasers_empty'),
        icon: DesignerArt.navShop,
        title: 'More is coming',
        message: 'More shop features are coming soon.',
      );
    }
    return PixelPanel(
      style: PixelBoxStyle.parchment,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PixelSectionTitle(
            'Coming soon',
            icon: DesignerArt.navShop,
            value: '${state.teasers.length}',
            valueColor: PixelPalette.greenDark,
          ),
          SizedBox(height: grid.px(1)),
          for (var i = 0; i < state.teasers.length; i++) ...[
            if (i > 0)
              Container(height: grid.unit, color: PixelPalette.paperDim),
            _teaserCard(context, grid, state.teasers[i]),
          ],
        ],
      ),
    );
  }

  Widget _teaserCard(BuildContext context, PixelGrid grid, ShopTeaser teaser) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: grid.px(2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: grid.px(2),
            runSpacing: grid.px(1),
            children: [
              const PixelChip('Coming soon', style: PixelBoxStyle.slot),
              if (teaser.etaText != null)
                PixelChip(teaser.etaText!, style: PixelBoxStyle.gold),
            ],
          ),
          SizedBox(height: grid.px(2)),
          Text(teaser.title, style: PixelType.title(context)),
          SizedBox(height: grid.px(1)),
          Text(
            teaser.description,
            style: PixelType.body(context, color: PixelPalette.slate),
          ),
        ],
      ),
    );
  }
}
