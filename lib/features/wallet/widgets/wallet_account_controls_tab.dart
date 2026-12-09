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
import '../../auth/providers/auth_provider.dart';
import '../providers/chain_info_provider.dart';

/// Plan 134: Account & Web3 Controls tab inside `/transactions`.
class WalletAccountControlsTab extends ConsumerStatefulWidget {
  const WalletAccountControlsTab({
    super.key,
    required this.chainInfo,
    required this.onWalletChanged,
  });

  final ChainInfoModel chainInfo;
  final VoidCallback onWalletChanged;

  @override
  ConsumerState<WalletAccountControlsTab> createState() =>
      _WalletAccountControlsTabState();
}

class _WalletAccountControlsTabState
    extends ConsumerState<WalletAccountControlsTab> {
  bool _unlinking = false;

  Future<void> _confirmAndUnlink() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: PixelPalette.paper,
        title: Text(
          'Unlink EVM Wallet?',
          style: PixelType.body(dialogCtx, color: PixelPalette.ink)
              .copyWith(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Your off-chain Explorer Points, vouchers, and quest history stay safe. Already-minted Soulbound Badges remain on-chain at the old address, and future badges will wait until you link a wallet again.',
          style: PixelType.small(dialogCtx, color: PixelPalette.slate),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Unlink'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _unlinking = true);
    final ok = await ref.read(authProvider.notifier).unbindWallet();
    if (!mounted) return;
    setState(() => _unlinking = false);

    if (ok) {
      showPixelToast(context, 'Wallet unlinked. Off-chain points kept safe.');
      widget.onWalletChanged();
    } else {
      final err = ref.read(authProvider).error ?? 'Could not unlink wallet.';
      showPixelToast(context, err);
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final user = ref.watch(authProvider).user;
    final metaAsync = ref.watch(walletAccountMetaProvider);
    final wallet = user?.walletAddress?.trim() ?? '';
    final hasWallet = wallet.isNotEmpty;
    final meta = metaAsync.valueOrNull ?? WalletAccountMeta.empty;

    return Column(
      key: const ValueKey('transactions_account_tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PixelSectionTitle('Linked Blockchain Account'),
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
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PixelChip(
                    hasWallet ? 'WALLET LINKED' : 'OFF-CHAIN MODE',
                    style: hasWallet ? PixelBoxStyle.green : PixelBoxStyle.slot,
                    textColor:
                        hasWallet ? PixelPalette.white : PixelPalette.ink,
                  ),
                  if (meta.authMode != null)
                    PixelChip(
                      meta.authMode == 'signature'
                          ? 'SIGNATURE AUTH'
                          : 'LOCAL DEV AUTH',
                      style: PixelBoxStyle.slot,
                    ),
                ],
              ),
              SizedBox(height: grid.px(2)),
              Text(
                hasWallet
                    ? wallet
                    : 'No EVM wallet linked yet. Linking is gasless and lets the server mint your earned Soulbound Badges on ${widget.chainInfo.name}.',
                style: PixelType.small(context, color: PixelPalette.ink),
              ),
              SizedBox(height: grid.px(2)),
              Wrap(
                spacing: grid.px(2),
                runSpacing: grid.px(1),
                children: [
                  if (hasWallet) ...[
                    PixelButton(
                      key: const ValueKey('account_copy_wallet'),
                      label: 'Copy Address',
                      variant: PixelButtonVariant.secondary,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: wallet));
                        showPixelToast(context, 'Wallet address copied.');
                      },
                    ),
                    PixelButton(
                      key: const ValueKey('account_open_scan'),
                      label: 'PolygonScan',
                      onPressed: () =>
                          _openUrl(widget.chainInfo.addressUrl(wallet)),
                    ),
                    PixelButton(
                      key: const ValueKey('account_unlink_wallet'),
                      label: _unlinking ? 'Unlinking…' : 'Unlink Wallet',
                      variant: PixelButtonVariant.danger,
                      onPressed: _unlinking ? null : _confirmAndUnlink,
                    ),
                  ] else
                    PixelButton(
                      key: const ValueKey('account_link_wallet'),
                      label: 'Link EVM Wallet',
                      onPressed: () async {
                        await context.push('/wallet/connect');
                        widget.onWalletChanged();
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: grid.px(3)),
        const PixelSectionTitle('Mobile Signing & Security'),
        SizedBox(height: grid.px(2)),
        PixelPanel(
          style: PixelBoxStyle.parchment,
          padding: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'External Wallet Signing',
                style: PixelType.body(context, color: PixelPalette.ink)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: grid.px(1)),
              Text(
                'On Android, wallet ownership is verified via an external EVM wallet (MetaMask / WalletConnect). Signing is a free account-ownership check — no gas or token transfer is requested.',
                style: PixelType.small(context, color: PixelPalette.slate),
              ),
            ],
          ),
        ),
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
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Wallet-Gated Email Rebind',
                    style: PixelType.body(context, color: PixelPalette.ink)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                  PixelChip(
                    meta.emailChangeEligible == true
                        ? 'ELIGIBLE'
                        : meta.emailChangeBadge ??
                            (hasWallet ? 'UNAVAILABLE' : 'NEEDS WALLET'),
                    style: meta.emailChangeEligible == true
                        ? PixelBoxStyle.green
                        : PixelBoxStyle.slot,
                    textColor: meta.emailChangeEligible == true
                        ? PixelPalette.white
                        : PixelPalette.ink,
                  ),
                ],
              ),
              SizedBox(height: grid.px(1)),
              Text(
                meta.emailChangeText ??
                    'Rebinding your login email requires a linked wallet signature plus email OTP verification.',
                style: PixelType.small(context, color: PixelPalette.slate),
              ),
              SizedBox(height: grid.px(2)),
              Wrap(
                spacing: grid.px(2),
                runSpacing: grid.px(1),
                children: [
                  PixelButton(
                    key: const ValueKey('account_change_email_btn'),
                    label: 'Change Email',
                    variant: PixelButtonVariant.secondary,
                    onPressed: () => context.push('/settings/change-email'),
                  ),
                  PixelButton(
                    key: const ValueKey('account_open_badges_btn'),
                    label: 'Badge Case',
                    variant: PixelButtonVariant.secondary,
                    onPressed: () => context.push('/profile/badges'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
