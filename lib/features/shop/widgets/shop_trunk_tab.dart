part of '../screens/shop_screen.dart';

// Plan 131 C.1: split out of shop_screen.dart.
extension _ShopTrunkTab on _ShopScreenState {
  Widget _myItems(
    BuildContext context,
    PixelGrid grid,
    CosmeticsState state,
    VoucherState voucherState,
    String name,
    String? avatar,
  ) {
    if (state.isLoading && state.owned.isEmpty) {
      return const Center(child: PixelLoader(label: 'Loading your items'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PixelSegmented(
          flat: true,
          items: const ['My Look', 'My Vouchers'],
          itemKeys: const [
            ValueKey('shop_inv_look'),
            ValueKey('shop_inv_vouchers'),
          ],
          selectedIndex: _inventoryVouchers ? 1 : 0,
          onChanged: (i) => _update(() => _inventoryVouchers = i == 1),
        ),
        SizedBox(height: grid.px(3)),
        if (!_inventoryVouchers && state.owned.isEmpty)
          PixelEmptyState(
            key: const ValueKey('shop_owned_empty'),
            icon: DesignerArt.gem,
            title: 'No cosmetics owned',
            message: 'Owned cosmetics and unlocks show up here.',
            action: PixelButton(
              key: const ValueKey('shop_browse_cosmetics'),
              label: 'Browse cosmetics',
              variant: PixelButtonVariant.primary,
              onPressed: () => _update(() => _selectedTab = 0),
            ),
          )
        else if (!_inventoryVouchers)
          for (final kind in const [
            'banner',
            'frame',
            'title',
            'name_color'
          ]) ...[
            if (state.owned.any((owned) => owned.item.kind == kind)) ...[
              PixelPanel(
                style: PixelBoxStyle.quiet,
                textured: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PixelSectionTitle(
                      _kindLabel(kind),
                      icon: DesignerArt.gem,
                      value:
                          '${state.owned.where((o) => o.item.kind == kind).length}',
                      valueColor: PixelPalette.greenDark,
                    ),
                    SizedBox(height: grid.px(1)),
                    for (final entry in state.owned
                        .where((o) => o.item.kind == kind)
                        .toList()
                        .asMap()
                        .entries) ...[
                      if (entry.key > 0)
                        Container(
                          height: grid.unit,
                          color: PixelPalette.paperDim,
                        ),
                      GestureDetector(
                        key: ValueKey('shop_owned_${entry.value.item.id}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _showCosmeticPreview(entry.value.item, 0),
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: grid.px(2)),
                          child: Row(
                            children: [
                              _cosmeticSwatch(context, grid, entry.value.item),
                              SizedBox(width: grid.px(2)),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(entry.value.item.name,
                                        style: PixelType.title(context)),
                                    Text(
                                      entry.value.source == 'achievement'
                                          ? 'Achievement unlock'
                                          : entry.value.source == 'grant'
                                              ? 'Admin grant'
                                              : 'Purchased',
                                      style: PixelType.body(
                                        context,
                                        color: PixelPalette.slate,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(width: grid.px(1)),
                              PixelButton(
                                key: ValueKey(
                                    'shop_owned_equip_${entry.value.item.id}'),
                                label: entry.value.item.equipped
                                    ? 'Unequip'
                                    : 'Equip',
                                variant: PixelButtonVariant.secondary,
                                style: PixelBoxStyle.quietPaper,
                                textColor: PixelPalette.greenDark,
                                onPressed: () async {
                                  final error = await ref
                                      .read(cosmeticsProvider.notifier)
                                      .equip(entry.value.item,
                                          clear: entry.value.item.equipped);
                                  if (error != null && context.mounted) {
                                    showPixelToast(context, error);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(height: grid.px(2)),
            ],
          ],
        if (!_inventoryVouchers)
          const SizedBox.shrink()
        else if (voucherState.redeemedVouchers.isEmpty)
          PixelEmptyState(
            key: const ValueKey('shop_redeemed_empty'),
            icon: DesignerArt.handshake,
            title: 'No redeemed vouchers yet',
            message:
                'Complete quests to earn points and explore rewards from participating local merchants.',
            action: PixelButton(
              label: 'Browse merchant offers',
              variant: PixelButtonVariant.secondary,
              style: PixelBoxStyle.quietPaper,
              textColor: PixelPalette.greenDark,
              onPressed: () => _update(() => _selectedTab = 1),
            ),
          )
        else
          PixelPanel(
            style: PixelBoxStyle.quiet,
            textured: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PixelSectionTitle(
                  'My vouchers',
                  icon: DesignerArt.handshake,
                  value: '${voucherState.redeemedVouchers.length}',
                  valueColor: PixelPalette.greenDark,
                ),
                SizedBox(height: grid.px(1)),
                for (var i = 0;
                    i < voucherState.redeemedVouchers.length;
                    i++) ...[
                  if (i > 0)
                    Container(
                      height: grid.unit,
                      color: PixelPalette.paperDim,
                    ),
                  _redeemedCard(
                      context, grid, voucherState.redeemedVouchers[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _redeemedCard(
      BuildContext context, PixelGrid grid, RedeemedVoucherModel redeemed) {
    return KeyedSubtree(
      key: ValueKey('shop_redeemed_${redeemed.code}'),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: grid.px(2)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: grid.px(2),
              runSpacing: grid.px(1),
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                redeemed.usedAt == null
                    ? PixelChip(
                        tr(context, en: 'Ready to use', tl: 'Magagamit'),
                        boxed: false,
                        textColor: PixelPalette.greenDark)
                    : PixelChip(tr(context, en: 'Used', tl: 'Nagamit na'),
                        boxed: false, textColor: PixelPalette.slate),
                Text(
                  redeemed.usedAt == null
                      ? tr(context,
                          en: 'Show it at the shop counter',
                          tl: 'Ipakita sa counter ng tindahan')
                      : tr(context,
                          en: 'Confirmed by the shop',
                          tl: 'Kumpirmado ng tindahan'),
                  style: PixelType.small(context, color: PixelPalette.slate),
                ),
              ],
            ),
            SizedBox(height: grid.px(2)),
            Text(redeemed.offerTitle, style: PixelType.title(context)),
            Text(
              redeemed.merchantName,
              style: PixelType.body(context, color: PixelPalette.slate),
            ),
            SizedBox(height: grid.px(2)),
            Wrap(
              spacing: grid.px(2),
              runSpacing: grid.px(2),
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PixelChip(
                  redeemed.code,
                  boxed: false,
                  textColor: PixelPalette.ink,
                ),
                PixelButton(
                  key: ValueKey('shop_show_qr_${redeemed.code}'),
                  label: tr(context, en: 'Show QR', tl: 'Ipakita ang QR'),
                  variant: PixelButtonVariant.secondary,
                  style: PixelBoxStyle.quietPaper,
                  textColor: PixelPalette.greenDark,
                  onPressed: () => _showRedeemedVoucherModal(context, redeemed),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
