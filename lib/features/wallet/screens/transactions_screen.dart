import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_background.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_nav.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/pixel/pixel_text_3d.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../navigation/widgets/nav_pixel_art.dart';
import '../providers/chain_info_provider.dart';
import '../providers/transactions_provider.dart';
import '../providers/wallet_provider.dart';
import '../widgets/blockchain_details_tab.dart';
import '../widgets/transaction_receipt_sheet.dart';
import '../widgets/wallet_account_controls_tab.dart';

enum _HubTab { transactions, account, blockchain }

/// Plan 134: Unified Traveler Wallet, Blockchain & Transactions Hub (`/transactions`).
/// Combines Receipts (`transactions`), Web3 Account Controls (`account`), and
/// Polygon Amoy Network/Contracts & Soulbound Badges (`blockchain`).
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({
    super.key,
    this.initialTab = 'transactions',
  });

  final String initialTab;

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  late _HubTab _tab;
  TransactionCategory _filter = TransactionCategory.all;

  @override
  void initState() {
    super.initState();
    _tab = _parseTab(widget.initialTab);
  }

  static _HubTab _parseTab(String raw) {
    switch (raw.toLowerCase()) {
      case 'account':
        return _HubTab.account;
      case 'blockchain':
        return _HubTab.blockchain;
      default:
        return _HubTab.transactions;
    }
  }

  static String _shortWallet(String address) => address.length > 14
      ? '${address.substring(0, 6)}…${address.substring(address.length - 4)}'
      : address;

  Future<void> _refreshAll() async {
    ref.invalidate(transactionsProvider);
    ref.invalidate(chainInfoProvider);
    ref.invalidate(onChainBadgesProvider);
    ref.invalidate(walletAccountMetaProvider);
    await Future.wait([
      ref.read(transactionsProvider.future).catchError((_) => const <TransactionRecord>[]),
      ref.read(walletProvider.notifier).fetchWallet(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final txAsync = ref.watch(transactionsProvider);
    final walletAsync = ref.watch(walletProvider);
    final chainInfo =
        ref.watch(chainInfoProvider).valueOrNull ?? ChainInfoModel.amoyFallback;
    final canPop = Navigator.of(context).canPop();

    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          final wallet = user?.walletAddress?.trim() ?? '';
          final walletModel = walletAsync.valueOrNull;
          final demoPoints = walletModel?.demoPoints ?? user?.demoPoints ?? 0;
          final govBalance = walletModel?.governanceBalance ?? 0;
          final scoutRep = walletModel?.scoutReputation ?? 0;

          return Scaffold(
            backgroundColor: PixelPalette.paper,
            body: DitherBackground(
              top: PixelPalette.paper,
              bottom: PixelPalette.parchment,
              child: Column(
                children: [
                  PixelAppBar(
                    title: 'Wallet & Transactions',
                    onBack:
                        canPop ? () => Navigator.of(context).maybePop() : null,
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      color: PixelPalette.green,
                      onRefresh: _refreshAll,
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(
                          grid.gutter,
                          grid.px(3),
                          grid.gutter,
                          grid.px(8) + MediaQuery.paddingOf(context).bottom,
                        ),
                        children: [
                          _walletBanner(
                            context,
                            grid,
                            wallet: wallet,
                            chainInfo: chainInfo,
                            demoPoints: demoPoints,
                            govBalance: govBalance,
                            scoutRep: scoutRep,
                          ),
                          SizedBox(height: grid.px(3)),
                          _tabStrip(context, grid),
                          SizedBox(height: grid.px(3)),
                          if (_tab == _HubTab.transactions) ...[
                            _filterStrip(context, grid),
                            SizedBox(height: grid.px(3)),
                            const PixelSectionTitle('Receipts'),
                            SizedBox(height: grid.px(2)),
                            txAsync.when(
                              loading: () => const Padding(
                                padding: EdgeInsets.all(24),
                                child: PixelLoader(label: 'Loading receipts…'),
                              ),
                              error: (err, _) => PixelPanel(
                                style: PixelBoxStyle.red,
                                padding: 3,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Could not load transactions.',
                                      style: PixelType.body(context,
                                          color: PixelPalette.white),
                                    ),
                                    SizedBox(height: grid.px(2)),
                                    PixelButton(
                                      label: 'Retry',
                                      variant: PixelButtonVariant.secondary,
                                      onPressed: () =>
                                          ref.invalidate(transactionsProvider),
                                    ),
                                  ],
                                ),
                              ),
                              data: (items) {
                                final filtered = _filter ==
                                        TransactionCategory.all
                                    ? items
                                    : items
                                        .where((t) => t.category == _filter)
                                        .toList();
                                if (filtered.isEmpty) {
                                  return PixelEmptyState(
                                    key: const ValueKey('transactions_empty'),
                                    icon: NavPixelArt.coin,
                                    title: 'No receipts yet',
                                    message: _filter == TransactionCategory.all
                                        ? 'No transactions recorded yet. Complete quests, redeem vouchers, or earn badges to get receipts here.'
                                        : 'No transactions in this category yet.',
                                  );
                                }
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (final tx in filtered) ...[
                                      _transactionCard(context, grid, tx),
                                      SizedBox(height: grid.px(2)),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ] else if (_tab == _HubTab.account)
                            WalletAccountControlsTab(
                              chainInfo: chainInfo,
                              onWalletChanged: _refreshAll,
                            )
                          else
                            BlockchainDetailsTab(
                              chainInfo: chainInfo,
                              onWalletChanged: _refreshAll,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _walletBanner(
    BuildContext context,
    PixelGrid grid, {
    required String wallet,
    required ChainInfoModel chainInfo,
    required int demoPoints,
    required int govBalance,
    required int scoutRep,
  }) {
    final hasWallet = wallet.isNotEmpty;
    return PixelPanel(
      style: PixelBoxStyle.wood,
      padding: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: grid.px(2),
            runSpacing: grid.px(1),
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                hasWallet ? 'LINKED WALLET' : 'OFF-CHAIN RECEIPTS',
                style: PixelType.small(context, color: PixelPalette.sun),
              ),
              PixelChip(
                '${chainInfo.name} · Testnet',
                style: PixelBoxStyle.gold,
              ),
            ],
          ),
          SizedBox(height: grid.px(1)),
          Text(
            hasWallet
                ? _shortWallet(wallet)
                : 'Every reward, voucher, and vote has a shareable receipt. Link a wallet for on-chain PolygonScan proof.',
            style: PixelType.body(context, color: PixelPalette.paper),
          ),
          SizedBox(height: grid.px(2)),
          Wrap(
            spacing: grid.px(2),
            runSpacing: grid.px(1),
            children: [
              PixelChip('$demoPoints pts (Off-Chain)',
                  style: PixelBoxStyle.parchment),
              PixelChip('$govBalance Gov JDQ', style: PixelBoxStyle.parchment),
              PixelChip('$scoutRep Scout Rep', style: PixelBoxStyle.parchment),
            ],
          ),
          SizedBox(height: grid.px(2)),
          Wrap(
            spacing: grid.px(2),
            runSpacing: grid.px(1),
            children: [
              if (hasWallet) ...[
                PixelButton(
                  key: const ValueKey('transactions_copy_wallet'),
                  label: 'Copy Address',
                  variant: PixelButtonVariant.secondary,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: wallet));
                    showPixelToast(context, 'Wallet address copied.');
                  },
                ),
                PixelButton(
                  key: const ValueKey('transactions_open_wallet_scan'),
                  label: 'PolygonScan',
                  onPressed: () async {
                    final uri = Uri.parse(chainInfo.addressUrl(wallet));
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri,
                          mode: LaunchMode.externalApplication);
                    }
                  },
                ),
              ] else
                PixelButton(
                  key: const ValueKey('transactions_link_wallet'),
                  label: 'Link Wallet',
                  variant: PixelButtonVariant.secondary,
                  onPressed: () async {
                    await context.push('/wallet/connect');
                    _refreshAll();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tabStrip(BuildContext context, PixelGrid grid) {
    const tabs = [
      (_HubTab.transactions, 'Transactions'),
      (_HubTab.account, 'Account'),
      (_HubTab.blockchain, 'Blockchain'),
    ];
    return Wrap(
      key: const ValueKey('transactions_hub_tabs'),
      spacing: grid.px(2),
      runSpacing: grid.px(1),
      children: [
        for (final (tab, label) in tabs)
          PixelChip(
            label,
            key: ValueKey('tx_hub_tab_${tab.name}'),
            style: _tab == tab ? PixelBoxStyle.green : PixelBoxStyle.parchment,
            textColor: _tab == tab ? PixelPalette.white : PixelPalette.ink,
            onTap: () => setState(() => _tab = tab),
          ),
      ],
    );
  }

  Widget _filterStrip(BuildContext context, PixelGrid grid) {
    const filters = [
      (TransactionCategory.all, 'All'),
      (TransactionCategory.onChain, 'On-Chain'),
      (TransactionCategory.rewards, 'Rewards'),
      (TransactionCategory.vouchers, 'Vouchers'),
      (TransactionCategory.governance, 'Votes'),
    ];
    return Wrap(
      key: const ValueKey('transactions_filter_strip'),
      spacing: grid.px(2),
      runSpacing: grid.px(1),
      children: [
        for (final (cat, label) in filters)
          PixelChip(
            label,
            key: ValueKey('tx_filter_${cat.name}'),
            style:
                _filter == cat ? PixelBoxStyle.gold : PixelBoxStyle.parchment,
            onTap: () => setState(() => _filter = cat),
          ),
      ],
    );
  }

  Widget _transactionCard(
    BuildContext context,
    PixelGrid grid,
    TransactionRecord tx,
  ) {
    final quickCopyPayload = tx.txUrl ?? tx.txHash ?? tx.shareableReceiptText();
    final quickCopyLabel = tx.hasBlockchainProof ? 'COPY SCAN' : 'COPY';

    return GestureDetector(
      key: ValueKey('tx_row_${tx.receiptId}'),
      onTap: () => showTransactionReceiptSheet(context, tx),
      child: PixelPanel(
        style: PixelBoxStyle.parchment,
        padding: 3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: grid.px(2),
              runSpacing: grid.px(1),
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  tx.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PixelType.body(context, color: PixelPalette.ink)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  tx.amountLabel,
                  style: PixelType.body(
                    context,
                    color:
                        tx.isCredit ? PixelPalette.greenDeep : PixelPalette.ink,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            if (tx.subtitle.isNotEmpty) ...[
              SizedBox(height: grid.px(1)),
              Text(
                tx.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PixelType.small(context, color: PixelPalette.slate),
              ),
            ],
            SizedBox(height: grid.px(1)),
            Text(
              tx.formattedTimestamp,
              style: PixelType.small(context, color: PixelPalette.slate),
            ),
            SizedBox(height: grid.px(2)),
            Wrap(
              spacing: grid.px(2),
              runSpacing: grid.px(1),
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PixelChip(
                  tx.status,
                  style: tx.hasBlockchainProof
                      ? PixelBoxStyle.green
                      : PixelBoxStyle.slot,
                  textColor: tx.hasBlockchainProof
                      ? PixelPalette.white
                      : PixelPalette.ink,
                ),
                _TapTarget(
                  key: ValueKey('tx_quick_copy_${tx.receiptId}'),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: quickCopyPayload));
                    showPixelToast(
                      context,
                      tx.hasBlockchainProof
                          ? 'Blockchain scan link copied.'
                          : 'Receipt copied.',
                    );
                  },
                  child: PixelChip(quickCopyLabel, style: PixelBoxStyle.gold),
                ),
                _TapTarget(
                  key: ValueKey('tx_receipt_${tx.receiptId}'),
                  onTap: () => showTransactionReceiptSheet(context, tx),
                  child:
                      const PixelChip('RECEIPT ›', style: PixelBoxStyle.slot),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Plan 131 D.4: a chip-sized pill inside a 48 dp hit area.
class _TapTarget extends StatelessWidget {
  const _TapTarget({super.key, required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Center(widthFactor: 1, heightFactor: 1, child: child),
        ),
      ),
    );
  }
}
