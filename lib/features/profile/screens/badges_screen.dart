import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_art.dart';
import '../../../core/pixel/pixel_background.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_item_slot.dart';
import '../../../core/pixel/pixel_nav.dart';
import '../../../core/pixel/pixel_rpg.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../dashboard/providers/home_daily_provider.dart';
import '../../merchant/suki/suki_badge_art.dart';
import '../providers/profile_stats_provider.dart';
import '../showcase.dart';

const _medalEarned = PixelArt('medalEarned', [
  '....yy....yy....',
  '....yyy..yyy....',
  '.....yy..yy.....',
  '.....yyyyyy.....',
  '......yyyy......',
  '....ssssssss....',
  '...ssuussuuss...',
  '..ssuuuuuuuuss..',
  '..ssuuuuuuuuss..',
  '..ssuu6666uuss..',
  '..ssuu6666uuss..',
  '..ssuuuuuuuuss..',
  '...ssuussuuss...',
  '....ssssssss....',
  '.....ssssss.....',
  '................',
]);

class BadgesScreen extends ConsumerStatefulWidget {
  const BadgesScreen({super.key});

  @override
  ConsumerState<BadgesScreen> createState() => _BadgesScreenState();
}

class _BadgesScreenState extends ConsumerState<BadgesScreen> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final dailyAsync = ref.watch(homeDailyProvider);
    // Owner 2026-11-08: the real server badges (the same ones you can equip on
    // your profile), not a list worked out on the phone.
    final achievements =
        ref.watch(achievementsProvider).valueOrNull ?? const AchievementsData();

    final badges = [
      for (final b in achievements.catalog)
        (
          id: b.id,
          title: b.title,
          desc: b.description,
          state: achievements.has(b.id) ? BadgeState.earned : BadgeState.locked,
        ),
    ];
    final earnedCount =
        badges.where((b) => b.state == BadgeState.earned).length;

    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          final canPop = Navigator.of(context).canPop();

          return Scaffold(
            backgroundColor: PixelPalette.paper,
            body: DitherBackground(
              top: PixelPalette.paper,
              bottom: PixelPalette.parchment,
              child: Column(
                children: [
                  PixelAppBar(
                    title: 'Badges',
                    onBack: canPop
                        ? () => Navigator.of(context).maybePop()
                        : () => context.go('/profile'),
                  ),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        grid.gutter,
                        grid.px(3),
                        grid.gutter,
                        grid.px(8) + MediaQuery.paddingOf(context).bottom,
                      ),
                      children: [
                        dailyAsync.when(
                          data: (daily) => _stampsSummaryCard(
                              context, grid, daily, earnedCount, badges.length),
                          loading: () => const Center(
                              child: PixelLoader(label: 'Loading stamps')),
                          error: (_, __) => _stampsSummaryCard(
                            context,
                            grid,
                            null,
                            earnedCount,
                            badges.length,
                          ),
                        ),
                        SizedBox(height: grid.px(3)),
                        Text(
                          'Pangasinan Badge Case',
                          style: PixelType.title(context),
                        ),
                        SizedBox(height: grid.px(2)),
                        Wrap(
                          key: const ValueKey('badges_filter_bar'),
                          spacing: grid.px(1),
                          runSpacing: grid.px(1),
                          children: [
                            for (final (key, label) in [
                              ('all', 'All (${badges.length})'),
                              ('earned', 'Earned ($earnedCount)'),
                              (
                                'locked',
                                'Locked (${badges.length - earnedCount})'
                              ),
                            ])
                              PixelChip(
                                label,
                                key: ValueKey('badges_filter_$key'),
                                style: _filter == key
                                    ? PixelBoxStyle.gold
                                    : PixelBoxStyle.parchment,
                                textColor: PixelPalette.ink,
                                onTap: () => setState(() => _filter = key),
                              ),
                          ],
                        ),
                        SizedBox(height: grid.px(2)),
                        for (final b in badges.where((b) => switch (_filter) {
                              'earned' => b.state == BadgeState.earned,
                              'locked' => b.state != BadgeState.earned,
                              _ => true,
                            })) ...[
                          _badgeCard(context, grid, b),
                          SizedBox(height: grid.px(2)),
                        ],
                      ],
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

  Widget _stampsSummaryCard(
    BuildContext context,
    PixelGrid grid,
    HomeDailyState? daily,
    int earnedBadges,
    int totalBadges,
  ) {
    final stamps = daily?.stamps ?? 0;
    final streak = daily?.streak ?? 0;

    return PixelPanel(
      style: PixelBoxStyle.wood,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const PixelMicro(PixelMicroArt.sparkle, scale: 3),
              SizedBox(width: grid.px(1)),
              Expanded(
                child: Text(
                  'Passport & Medals',
                  style: PixelType.title(context, color: PixelPalette.paper),
                ),
              ),
            ],
          ),
          SizedBox(height: grid.px(2)),
          Row(
            children: [
              Expanded(
                child: PixelPanel(
                  style: PixelBoxStyle.gold,
                  padding: 1,
                  child: Column(
                    children: [
                      Text(
                        '$stamps',
                        style:
                            PixelType.numbers(context, color: PixelPalette.ink),
                      ),
                      Text(
                        stamps == 1 ? 'Stamp' : 'Stamps',
                        style: PixelType.small(context,
                            color: PixelPalette.woodNight),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: grid.px(2)),
              Expanded(
                child: PixelPanel(
                  style: PixelBoxStyle.parchment,
                  padding: 1,
                  child: Column(
                    children: [
                      Text(
                        '$streak ${streak == 1 ? 'Day' : 'Days'}',
                        style: PixelType.numbers(context,
                            color: PixelPalette.greenDark),
                      ),
                      Text(
                        'Streak',
                        style:
                            PixelType.small(context, color: PixelPalette.slate),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: grid.px(2)),
              Expanded(
                child: PixelPanel(
                  style: PixelBoxStyle.parchment,
                  padding: 1,
                  child: Column(
                    children: [
                      Text(
                        '$earnedBadges / $totalBadges',
                        style:
                            PixelType.numbers(context, color: PixelPalette.ink),
                      ),
                      Text(
                        totalBadges == 1 ? 'Badge' : 'Badges',
                        style:
                            PixelType.small(context, color: PixelPalette.slate),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  ({String label, String route}) _badgeAction(
      ({String id, String title, String desc, BadgeState state}) badge) {
    final text = '${badge.id} ${badge.title} ${badge.desc}'.toLowerCase();
    if (text.contains('juanchoice') ||
        text.contains('vote') ||
        text.contains('voting') ||
        text.contains('round')) {
      return (label: 'Vote in JuanChoice ›', route: '/juanchoice');
    }
    if (text.contains('suki') || text.contains('stamp')) {
      return (label: 'Open Suki Cards ›', route: '/suki');
    }
    if (text.contains('spot') ||
        text.contains('photo') ||
        text.contains('destination') ||
        text.contains('town')) {
      return (label: 'Explore Spots ›', route: '/explore');
    }
    return (label: 'Explore Quests ›', route: '/quests');
  }

  Widget _badgeCard(
    BuildContext context,
    PixelGrid grid,
    ({String id, String title, String desc, BadgeState state}) badge,
  ) {
    final isEarned = badge.state == BadgeState.earned;
    final isInProgress = badge.state == BadgeState.inProgress;
    final action = _badgeAction(badge);

    return PixelPanel(
      style: isEarned ? PixelBoxStyle.parchment : PixelBoxStyle.slot,
      padding: 2,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PixelItemSlot(
            icon: SukiBadgeArt.byKey[badge.id] ?? _medalEarned,
            size: 52,
            filled: isEarned,
            style: isEarned
                ? PixelItemSlotStyle.wood
                : PixelItemSlotStyle.stone,
          ),
          SizedBox(width: grid.px(2)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        badge.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: PixelType.title(context),
                      ),
                    ),
                    if (isEarned || isInProgress) ...[
                      SizedBox(width: grid.px(1)),
                      PixelChip(
                        isEarned ? 'EARNED' : 'IN PROGRESS',
                        style: isEarned
                            ? PixelBoxStyle.green
                            : PixelBoxStyle.gold,
                        textColor: isEarned
                            ? PixelPalette.white
                            : PixelPalette.ink,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  badge.desc,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: PixelType.body(context, color: PixelPalette.slate),
                ),
                if (!isEarned) ...[
                  const SizedBox(height: 6),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      pixelTick(context);
                      context.push(action.route);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        action.label,
                        style: PixelType.small(
                          context,
                          color: PixelPalette.greenDark,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
