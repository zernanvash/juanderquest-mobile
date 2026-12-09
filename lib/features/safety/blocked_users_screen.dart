import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_language.dart';
import '../../core/pixel/generated/pixel_palette.g.dart';
import '../../core/pixel/pixel_background.dart';
import '../../core/pixel/pixel_box.dart';
import '../../core/pixel/pixel_controls.dart';
import '../../core/pixel/pixel_feedback.dart';
import '../../core/pixel/pixel_grid.dart';
import '../../core/pixel/pixel_nav.dart';
import '../../core/pixel/pixel_text.dart';
import '../../core/theme/app_theme.dart';
import 'user_blocks.dart';

/// Plan 133 WP-2: Settings -> Blocked explorers, with Unblock.
class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocks = ref.watch(userBlocksProvider);
    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          final canPop = Navigator.of(context).canPop();
          final padding = EdgeInsets.fromLTRB(
            grid.gutter,
            grid.px(3),
            grid.gutter,
            grid.px(8) + MediaQuery.paddingOf(context).bottom,
          );
          return Scaffold(
            backgroundColor: PixelPalette.paper,
            body: DitherBackground(
              top: PixelPalette.paper,
              bottom: PixelPalette.parchment,
              child: Column(
                children: [
                  PixelAppBar(
                    title: tr(context,
                        en: 'Blocked explorers', tl: 'Mga Na-block'),
                    onBack:
                        canPop ? () => Navigator.of(context).maybePop() : null,
                  ),
                  Expanded(
                    child: blocks.when(
                      loading: () =>
                          const Center(child: PixelLoader(label: 'Loading')),
                      error: (_, __) => ListView(
                        padding: padding,
                        children: [
                          PixelEmptyState(
                            title: tr(context,
                                en: 'Could not load your block list',
                                tl: 'Hindi ma-load ang listahan'),
                            action: PixelButton(
                              key: const ValueKey('blocked_users_retry'),
                              label:
                                  tr(context, en: 'Try again', tl: 'Subukan'),
                              onPressed: () =>
                                  ref.read(userBlocksProvider.notifier).load(),
                            ),
                          ),
                        ],
                      ),
                      data: (list) => list.isEmpty
                          ? ListView(padding: padding, children: [
                              PixelEmptyState(
                                key: const ValueKey('blocked_users_empty'),
                                title: tr(context,
                                    en: 'No blocked explorers',
                                    tl: 'Walang na-block'),
                                message: tr(context,
                                    en: 'Block someone from their profile or '
                                        'a Plaza post to hide what they share.',
                                    tl: 'I-block mula sa kanilang profile o '
                                        'post sa Plaza.'),
                              ),
                            ])
                          : ListView(
                              padding: padding,
                              children: [
                                for (final b in list)
                                  Padding(
                                    padding:
                                        EdgeInsets.only(bottom: grid.px(2)),
                                    child: _BlockedRow(user: b),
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
}

class _BlockedRow extends ConsumerWidget {
  const _BlockedRow({required this.user});

  final BlockedUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid = PixelGrid.of(context);
    return PixelPanel(
      key: ValueKey('blocked_user_${user.id}'),
      style: PixelBoxStyle.parchment,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.displayName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PixelType.body(context, color: PixelPalette.ink)),
                if (user.handle != null)
                  Text('@${user.handle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          PixelType.small(context, color: PixelPalette.slate)),
              ],
            ),
          ),
          SizedBox(width: grid.px(2)),
          PixelButton(
            key: ValueKey('unblock_${user.id}'),
            label: tr(context, en: 'Unblock', tl: 'I-unblock'),
            variant: PixelButtonVariant.secondary,
            onPressed: () async {
              final ok =
                  await ref.read(userBlocksProvider.notifier).unblock(user.id);
              if (!context.mounted) return;
              showPixelToast(
                  context,
                  ok
                      ? tr(context,
                          en: '${user.displayName} is unblocked.',
                          tl: 'Na-unblock na si ${user.displayName}.')
                      : 'Could not unblock. Please try again.');
            },
          ),
        ],
      ),
    );
  }
}
