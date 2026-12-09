import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/pixel/pixel_text_3d.dart';
import '../providers/chain_info_provider.dart';

/// Plan 134: Blockchain Network, Smart Contracts & Soulbound Badges tab.
class BlockchainDetailsTab extends ConsumerWidget {
  const BlockchainDetailsTab({
    super.key,
    required this.chainInfo,
    required this.onWalletChanged,
  });

  final ChainInfoModel chainInfo;
  final VoidCallback onWalletChanged;

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid = PixelGrid.of(context);
    final badgesAsync = ref.watch(onChainBadgesProvider);

    return Column(
      key: const ValueKey('transactions_blockchain_tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PixelSectionTitle('Off-Chain vs Testnet Boundary'),
        SizedBox(height: grid.px(2)),
        PixelPanel(
          style: PixelBoxStyle.parchment,
          padding: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Off-Chain Economy (Live)',
                style: PixelType.body(context, color: PixelPalette.ink)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: grid.px(1)),
              Text(
                'Explorer Points (mJDQ), quests, quizzes, JuanChoice votes, cosmetics, and partner vouchers run in our off-chain PostgreSQL ledger with zero gas fees and no real-money value.',
                style: PixelType.small(context, color: PixelPalette.slate),
              ),
              SizedBox(height: grid.px(2)),
              Text(
                '${chainInfo.name} Testnet (Chain ${chainInfo.chainId})',
                style: PixelType.body(context, color: PixelPalette.greenDeep)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: grid.px(1)),
              Text(
                'Earned achievements are minted as non-transferable ERC-5192 Soulbound Badges (tJDB) to your linked wallet — the server issuer pays testnet gas. Test tokens (tJDQ) have no monetary value.',
                style: PixelType.small(context, color: PixelPalette.slate),
              ),
            ],
          ),
        ),
        SizedBox(height: grid.px(3)),
        const PixelSectionTitle('Network & Smart Contracts'),
        SizedBox(height: grid.px(2)),
        PixelPanel(
          style: PixelBoxStyle.parchment,
          padding: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: grid.px(2),
                runSpacing: grid.px(1),
                children: [
                  PixelChip('${chainInfo.name} (${chainInfo.chainId})',
                      style: PixelBoxStyle.gold),
                  PixelChip('${chainInfo.currency} Testnet',
                      style: PixelBoxStyle.slot),
                  PixelChip('${chainInfo.confirmations} Blocks',
                      style: PixelBoxStyle.slot),
                  PixelChip(
                    chainInfo.mintingEnabled
                        ? 'Minting Active'
                        : 'Minting Standby',
                    style: chainInfo.mintingEnabled
                        ? PixelBoxStyle.green
                        : PixelBoxStyle.slot,
                    textColor: chainInfo.mintingEnabled
                        ? PixelPalette.white
                        : PixelPalette.ink,
                  ),
                ],
              ),
              SizedBox(height: grid.px(2)),
              _contractRow(
                context,
                grid,
                label: 'Test Token (tJDQ · ERC-20)',
                address: chainInfo.tokenContract,
              ),
              SizedBox(height: grid.px(2)),
              _contractRow(
                context,
                grid,
                label: 'JDQTestDistributor',
                address: chainInfo.distributorContract,
              ),
              SizedBox(height: grid.px(2)),
              _contractRow(
                context,
                grid,
                label: 'Soulbound Badge (tJDB · ERC-5192)',
                address: chainInfo.badgeContract,
              ),
            ],
          ),
        ),
        SizedBox(height: grid.px(3)),
        const PixelSectionTitle('Soulbound Badges (tJDB)'),
        SizedBox(height: grid.px(2)),
        badgesAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: PixelLoader(label: 'Loading badge status…'),
          ),
          error: (_, __) => PixelPanel(
            style: PixelBoxStyle.parchment,
            padding: 3,
            child: Text(
              'Could not load on-chain badge status right now.',
              style: PixelType.small(context, color: PixelPalette.slate),
            ),
          ),
          data: (bundle) {
            if (bundle.badges.isEmpty) {
              return PixelPanel(
                style: PixelBoxStyle.parchment,
                padding: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No achievement badges earned yet.',
                      style: PixelType.body(context, color: PixelPalette.ink)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: grid.px(1)),
                    Text(
                      'Complete quests and trails to unlock achievements. Once earned, they mint automatically to your linked wallet.',
                      style: PixelType.small(context, color: PixelPalette.slate),
                    ),
                  ],
                ),
              );
            }

            final needsWallet =
                bundle.badges.any((b) => b.state == 'pending_wallet');

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (needsWallet) ...[
                  PixelPanel(
                    style: PixelBoxStyle.wood,
                    padding: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Some earned badges are waiting for a linked wallet.',
                          style: PixelType.small(context,
                              color: PixelPalette.paper),
                        ),
                        SizedBox(height: grid.px(2)),
                        PixelButton(
                          label: 'Link Wallet to Mint',
                          variant: PixelButtonVariant.secondary,
                          onPressed: () async {
                            await context.push('/wallet/connect');
                            onWalletChanged();
                          },
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: grid.px(2)),
                ],
                for (final badge in bundle.badges) ...[
                  PixelPanel(
                    style: PixelBoxStyle.parchment,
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
                              badge.title,
                              style: PixelType.body(context,
                                      color: PixelPalette.ink)
                                  .copyWith(fontWeight: FontWeight.w700),
                            ),
                            PixelChip(
                              badge.stateLabel,
                              style: badge.state == 'on_chain'
                                  ? PixelBoxStyle.green
                                  : PixelBoxStyle.slot,
                              textColor: badge.state == 'on_chain'
                                  ? PixelPalette.white
                                  : PixelPalette.ink,
                            ),
                            if (badge.tokenId != null)
                              PixelChip('#${badge.tokenId}',
                                  style: PixelBoxStyle.gold),
                          ],
                        ),
                        if (badge.description.isNotEmpty) ...[
                          SizedBox(height: grid.px(1)),
                          Text(
                            badge.description,
                            style: PixelType.small(context,
                                color: PixelPalette.slate),
                          ),
                        ],
                        if (badge.txUrl != null || badge.tokenUrl != null) ...[
                          SizedBox(height: grid.px(2)),
                          Wrap(
                            spacing: grid.px(2),
                            runSpacing: grid.px(1),
                            children: [
                              if (badge.txUrl != null)
                                PixelButton(
                                  label: 'Tx Scan',
                                  variant: PixelButtonVariant.secondary,
                                  onPressed: () => _openUrl(badge.txUrl!),
                                ),
                              if (badge.tokenUrl != null)
                                PixelButton(
                                  label: 'View NFT',
                                  onPressed: () => _openUrl(badge.tokenUrl!),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(height: grid.px(2)),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _contractRow(
    BuildContext context,
    PixelGrid grid, {
    required String label,
    required String address,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: PixelType.small(context, color: PixelPalette.ink)
              .copyWith(fontWeight: FontWeight.w700),
        ),
        SizedBox(height: grid.px(0.5)),
        Text(
          address,
          style: PixelType.small(context, color: PixelPalette.slate),
        ),
        SizedBox(height: grid.px(1)),
        Wrap(
          spacing: grid.px(2),
          runSpacing: grid.px(1),
          children: [
            PixelButton(
              label: 'Copy',
              variant: PixelButtonVariant.secondary,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: address));
                showPixelToast(context, 'Contract address copied.');
              },
            ),
            PixelButton(
              label: 'PolygonScan',
              onPressed: () => _openUrl(chainInfo.addressUrl(address)),
            ),
          ],
        ),
      ],
    );
  }
}
