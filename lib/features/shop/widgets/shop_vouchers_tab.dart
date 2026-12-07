part of '../screens/shop_screen.dart';

// Plan 131 C.1: split out of shop_screen.dart.
extension _ShopVouchersTab on _ShopScreenState {
  Widget _vouchers(
    BuildContext context,
    PixelGrid grid,
    VoucherState state,
    int points,
  ) {
    if (state.isLoading && state.vouchers.isEmpty) {
      return const Center(child: PixelLoader(label: 'Loading vouchers'));
    }
    if (state.error != null && state.vouchers.isEmpty) {
      return _errorPanel(context, grid, state.error!, () {
        ref.read(voucherProvider.notifier).fetchVouchers();
      });
    }
    if (state.vouchers.isEmpty) {
      return PixelEmptyState(
        key: const ValueKey('shop_vouchers_empty'),
        icon: DesignerArt.handshake,
        title: 'No active vouchers',
        message: 'Check back soon for new partner merchant offers.',
        action: PixelButton(
          label: 'Refresh',
          variant: PixelButtonVariant.secondary,
          onPressed: () => ref.read(voucherProvider.notifier).fetchVouchers(),
        ),
      );
    }
    return PixelPanel(
      style: PixelBoxStyle.parchment,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PixelSectionTitle(
            'Vouchers',
            icon: DesignerArt.handshake,
            value: '${state.vouchers.length}',
            valueColor: PixelPalette.greenDark,
          ),
          SizedBox(height: grid.px(1)),
          for (var i = 0; i < state.vouchers.length; i++) ...[
            if (i > 0)
              Container(height: grid.unit, color: PixelPalette.paperDim),
            _voucherCard(context, grid, state.vouchers[i], points),
          ],
        ],
      ),
    );
  }

  Widget _voucherCard(
    BuildContext context,
    PixelGrid grid,
    VoucherModel voucher,
    int userPoints,
  ) {
    final canAfford = userPoints >= voucher.costPoints;
    return KeyedSubtree(
      key: ValueKey('shop_voucher_${voucher.id}'),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: grid.px(2)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (voucher.availability == 'preview') ...[
              const PixelChip(
                'Sample offer · Partner coming soon',
                style: PixelBoxStyle.gold,
              ),
              SizedBox(height: grid.px(2)),
            ],
            Wrap(
              spacing: grid.px(2),
              runSpacing: grid.px(1),
              children: [
                PixelChip(voucher.category.replaceAll('_', ' '),
                    style: PixelBoxStyle.slot),
                MjdqChip(
                  voucher.costPoints,
                  style: canAfford ? PixelBoxStyle.coin : PixelBoxStyle.slot,
                  textColor: canAfford ? PixelPalette.paper : PixelPalette.ink,
                ),
                if (voucher.remainingStock != null)
                  PixelChip(
                    voucher.isOutOfStock
                        ? 'Out of stock'
                        : '${voucher.remainingStock} left',
                    style: voucher.isOutOfStock
                        ? PixelBoxStyle.stone
                        : PixelBoxStyle.parchment,
                    textColor: voucher.isOutOfStock
                        ? PixelPalette.white
                        : PixelPalette.ink,
                  ),
                if (voucher.validDays != null)
                  PixelChip(
                    'Valid ${voucher.validDays}d',
                    style: PixelBoxStyle.slot,
                  ),
              ],
            ),
            SizedBox(height: grid.px(2)),
            Text(voucher.offerTitle, style: PixelType.title(context)),
            SizedBox(height: grid.px(1)),
            // v0.3.10: the shop name opens its public page.
            GestureDetector(
              key: ValueKey('shop_voucher_merchant_${voucher.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: voucher.merchantId.isEmpty
                  ? null
                  : () => openMerchantPage(context, voucher.merchantId),
              child: Text(
                voucher.merchantId.isEmpty
                    ? voucher.merchantName
                    : '${voucher.merchantName} >',
                style: PixelType.body(
                  context,
                  color: voucher.merchantId.isEmpty
                      ? PixelPalette.slate
                      : PixelPalette.greenDark,
                ),
              ),
            ),
            Text(
              voucher.location,
              style: PixelType.small(context, color: PixelPalette.slate),
            ),
            if (voucher.description.isNotEmpty) ...[
              SizedBox(height: grid.px(2)),
              Text(
                voucher.description,
                style: PixelType.body(context, color: PixelPalette.slate),
              ),
            ],
            SizedBox(height: grid.px(3)),
            if (!voucher.redeemable)
              Text(
                'Planned offer · ${voucher.costPoints} mJDQ · not redeemable yet',
                style: PixelType.body(
                  context,
                  color: PixelPalette.slate,
                ),
              )
            else
              PixelButton(
                key: ValueKey('shop_redeem_${voucher.id}'),
                label: voucher.isOutOfStock
                    ? 'Out of stock'
                    : canAfford
                        ? 'Redeem voucher'
                        : 'Need ${voucher.costPoints - userPoints} more mJDQ',
                expand: true,
                onPressed:
                    canAfford && voucher.redeemable && !voucher.isOutOfStock
                        ? () async {
                            // Owner 2026-11-19: vouchers need no wallet.
                            _showVoucherConfirmationDialog(
                              context: context,
                              voucher: voucher,
                              userPoints: userPoints,
                            );
                          }
                        : null,
              ),
          ],
        ),
      ),
    );
  }
}
