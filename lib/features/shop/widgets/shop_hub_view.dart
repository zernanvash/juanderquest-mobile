part of '../screens/shop_screen.dart';

// Plan 131 C.1: the Shop hub as an RPG bazaar. A dark-wood awning, the
// merchant hub on top (owner 2026-11-18: "Move merchant on top"), a 2×2 grid
// of stall tiles, then compact action rows. Every icon sits in the same
// 24 dp box (stall art 28 dp).
extension _ShopHubView on _ShopScreenState {
  static const _categoryIcons = <int, PixelArt>{
    0: DesignerArt.gem,
    1: DesignerArt.handshake,
    2: DesignerArt.navShop,
    3: DesignerArt.navProfile,
  };

  /// Stall order in the 2×2 grid: Cosmetics, Vouchers / Inventory, Soon.
  static const _stallOrder = <int>[0, 1, 3, 2];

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
    final stalls = [
      for (final id in _stallOrder)
        _ShopScreenState._categories.firstWhere((c) => c.$1 == id),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Plan 107: Suki Cards first (my cards + Scan Suki).
        const ShopSukiSection(),
        SizedBox(height: grid.px(2)),
        _awning(context, grid),
        SizedBox(height: grid.px(2)),
        _merchantHubCard(context, grid),
        SizedBox(height: grid.px(2)),
        for (var row = 0; row < stalls.length; row += 2) ...[
          if (row > 0) const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                    child: _categoryCard(context, grid, stalls[row], count)),
                const SizedBox(width: 8),
                Expanded(
                  child: row + 1 < stalls.length
                      ? _categoryCard(context, grid, stalls[row + 1], count)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: grid.px(2)),
        _partnerDirectoryCard(context, grid),
        const SizedBox(height: 8),
        _hubActionRow(
          context,
          grid,
          key: const ValueKey('shop_transactions_card'),
          icon: DesignerArt.stampIcon,
          title: 'Transactions & Receipts',
          subtitle: 'View invoices, share proof & copy PolygonScan links',
          onTap: () => context.push('/transactions'),
        ),
      ],
    );
  }

  /// Plan 137 WP2: plain section heading (no full-width raised awning bar).
  Widget _awning(BuildContext context, PixelGrid grid) {
    return Padding(
      key: const ValueKey('shop_bazaar_awning'),
      padding: EdgeInsets.symmetric(vertical: grid.px(1)),
      child: Row(
        children: [
          const SizedBox.square(
            dimension: 24,
            child: Center(child: PixelIconFit(DesignerArt.navShop, box: 24)),
          ),
          SizedBox(width: grid.px(2)),
          Expanded(
            child: Text(
              'Bazaar stalls',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PixelType.title(context, color: PixelPalette.ink),
            ),
          ),
        ],
      ),
    );
  }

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
        style: PixelBoxStyle.quiet,
        padding: 2,
        textured: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              key: ValueKey('shop_stall_icon_${category.$1}'),
              dimension: 28,
              child: Center(
                child: PixelIconFit(_categoryIcons[category.$1]!, box: 28),
              ),
            ),
            SizedBox(height: grid.px(1)),
            Text(
              category.$2,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PixelType.title(context),
            ),
            SizedBox(height: grid.px(1)),
            Text(
              count(category.$1),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PixelType.small(context, color: PixelPalette.slate),
            ),
            SizedBox(height: grid.px(1)),
            Text(
              category.$3,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: PixelType.small(context, color: PixelPalette.slate),
            ),
          ],
        ),
      ),
    );
  }

  /// One compact hub row: 24 dp icon box, title + subtitle, flush-right `>`.
  Widget _hubActionRow(
    BuildContext context,
    PixelGrid grid, {
    required Key key,
    required PixelArt icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    PixelBoxStyle style = PixelBoxStyle.parchment,
    Color textColor = PixelPalette.ink,
    Color subtitleColor = PixelPalette.slate,
  }) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: () {
        pixelTick(context);
        onTap();
      },
      child: PixelPanel(
        style: style.copyWith(corner: 2, shadowPx: 0, bevel: false),
        padding: 1,
        textured: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: grid.px(2),
              vertical: grid.px(1),
            ),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 24,
                  child: Center(child: PixelIconFit(icon, box: 24)),
                ),
                SizedBox(width: grid.px(2)),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: PixelType.body(context, color: textColor),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: PixelType.small(context, color: subtitleColor),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: grid.px(1)),
                Text('>', style: PixelType.body(context, color: textColor)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Plan 95: the merchant hub row opens the merchant journey at the step
  /// this traveler is on.
  Widget _merchantHubCard(BuildContext context, PixelGrid grid) {
    final hub = ref.watch(merchantHubStatusProvider).valueOrNull ??
        MerchantHubStatus.none;
    return _hubActionRow(
      context,
      grid,
      key: const ValueKey('shop_merchant_hub_button'),
      icon: DesignerArt.salakot,
      title: hub.state == MerchantHubState.none ||
              hub.state == MerchantHubState.rejected
          ? 'Merchant hub'
          : hub.label,
      style: PixelBoxStyle.wood,
      textColor: PixelPalette.paper,
      onTap: () => context.push(hub.route),
    );
  }

  Widget _partnerDirectoryCard(BuildContext context, PixelGrid grid) {
    return _hubActionRow(
      context,
      grid,
      key: const ValueKey('shop_browse_partners_button'),
      icon: DesignerArt.handshake,
      title: 'Browse Partner Shops',
      subtitle: 'Find Pangasinan merchants, offers & Suki cards',
      onTap: () {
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
    );
  }
}
