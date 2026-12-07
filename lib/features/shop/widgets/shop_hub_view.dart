part of '../screens/shop_screen.dart';

// Plan 131 C.1: split out of shop_screen.dart.
extension _ShopHubView on _ShopScreenState {
  Widget _hub(
    BuildContext context,
    PixelGrid grid,
    CosmeticsState cosmetics,
    VoucherState vouchers,
  ) {
    String count(int id) => switch (id) {
          0 => '${cosmetics.items.length} items',
          1 => '${vouchers.vouchers.length} offers',
          2 => '${cosmetics.teasers.length} soon',
          _ => '${cosmetics.owned.length} owned',
        };
    // Owner 2026-11-18: "Move merchant on top and the cosmetics and others
    // below to allow scalability": the merchant hub first, then one
    // full-width row per category, so more categories fit later.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Plan 107: Suki Cards first (my cards + Scan Suki).
        const ShopSukiSection(),
        SizedBox(height: grid.px(2)),
        _merchantHubCard(context, grid),
        for (final category in _ShopScreenState._categories) ...[
          SizedBox(height: grid.px(2)),
          _categoryCard(context, grid, category, count),
        ],
        SizedBox(height: grid.px(2)),
        _partnerDirectoryCard(context, grid),
        SizedBox(height: grid.px(2)),
        GestureDetector(
          key: const ValueKey('shop_transactions_card'),
          behavior: HitTestBehavior.opaque,
          onTap: () => context.push('/transactions'),
          child: PixelPanel(
            style: PixelBoxStyle.parchment.copyWith(corner: 2, shadowPx: 1),
            padding: 2,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Transactions & Receipts',
                          style: PixelType.title(context)),
                      SizedBox(height: grid.px(1)),
                      Text(
                        'View invoices, share proof & copy PolygonScan links',
                        style:
                            PixelType.small(context, color: PixelPalette.slate),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: grid.px(2)),
                const PixelChip('OPEN ›', style: PixelBoxStyle.gold),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static const _categoryIcons = <int, PixelArt>{
    0: DesignerArt.gem,
    1: DesignerArt.handshake,
    2: DesignerArt.navShop,
    3: DesignerArt.navProfile,
  };

  Widget _categoryCard(
    BuildContext context,
    PixelGrid grid,
    (int, String, String) category,
    String Function(int) count,
  ) {
    return GestureDetector(
      key: ValueKey('shop_tab_${category.$1}'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        pixelTick(context);
        _update(() => _selectedTab = category.$1);
      },
      child: PixelPanel(
        style: PixelBoxStyle.parchment.copyWith(corner: 2, shadowPx: 1),
        padding: 2,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox.square(
                  dimension: 24,
                  child: FittedBox(
                    child: PixelSprite(_categoryIcons[category.$1]!, scale: 1),
                  ),
                ),
                SizedBox(width: grid.px(1)),
                Flexible(
                  child: Text(
                    count(category.$1),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PixelType.small(context, color: PixelPalette.slate),
                  ),
                ),
              ],
            ),
            SizedBox(height: grid.px(1)),
            Text(category.$2, style: PixelType.title(context)),
            SizedBox(height: grid.px(1)),
            Text(
              category.$3,
              style: PixelType.small(context, color: PixelPalette.slate),
            ),
          ],
        ),
      ),
    );
  }

  /// Plan 95: the 5th storefront card opens the merchant journey at the
  /// step this traveler is on.
  Widget _merchantHubCard(BuildContext context, PixelGrid grid) {
    final hub = ref.watch(merchantHubStatusProvider).valueOrNull ??
        MerchantHubStatus.none;
    return GestureDetector(
      key: const ValueKey('shop_merchant_hub_button'),
      onTap: () {
        pixelTick(context);
        context.push(hub.route);
      },
      child: PixelPanel(
        style: PixelBoxStyle.wood.copyWith(corner: 2, shadowPx: 1),
        padding: 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.symmetric(
            horizontal: grid.px(2),
            vertical: grid.px(1),
          ),
          child: Row(
            children: [
              const SizedBox.square(
                dimension: 16,
                child: FittedBox(
                  child: PixelSprite(DesignerArt.salakot, scale: 1),
                ),
              ),
              SizedBox(width: grid.px(1)),
              Flexible(
                child: Text(
                  hub.state == MerchantHubState.none ||
                          hub.state == MerchantHubState.rejected
                      ? 'Merchant hub'
                      : hub.label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: PixelType.small(context, color: PixelPalette.paper),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _partnerDirectoryCard(BuildContext context, PixelGrid grid) {
    return GestureDetector(
      key: const ValueKey('shop_browse_partners_button'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        pixelTick(context);
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          router.push('/merchants');
        } else {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const MerchantDirectoryScreen(),
            ),
          );
        }
      },
      child: PixelPanel(
        style: PixelBoxStyle.parchment.copyWith(corner: 2, shadowPx: 1),
        padding: 2,
        child: Row(
          children: [
            const SizedBox.square(
              dimension: 20,
              child: FittedBox(
                child: PixelSprite(DesignerArt.salakot, scale: 1),
              ),
            ),
            SizedBox(width: grid.px(2)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Browse Partner Shops', style: PixelType.title(context)),
                  Text(
                    'Find Pangasinan merchants, offers & Suki cards',
                    style: PixelType.small(context, color: PixelPalette.slate),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
