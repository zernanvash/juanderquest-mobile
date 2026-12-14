import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/audio/game_audio.dart';
import '../../core/pixel/generated/designer_art.g.dart';
import '../../core/pixel/generated/pixel_palette.g.dart';
import '../../core/pixel/pixel_background.dart';
import '../../core/pixel/pixel_box.dart';
import '../../core/pixel/pixel_controls.dart';
import '../../core/pixel/pixel_feedback.dart';
import '../../core/pixel/pixel_grid.dart';
import '../../core/pixel/pixel_nav.dart';
import '../onboarding/page_tutorials.dart';
import '../../core/pixel/pixel_text_3d.dart';
import '../../core/pixel/pixel_text.dart';
import '../../core/services/push_service.dart';
import '../../core/theme/app_theme.dart';
import '../auth/providers/auth_provider.dart';
import '../cosmetics/widgets/cosmetic_avatar.dart';
import '../quests/widgets/fit_pixel_segmented.dart';
import '../spots/widgets/spot_like_heart.dart';
import '../settings/home_town.dart';
import 'activity_text.dart';
import 'plaza_art.dart';
import 'plaza_models.dart';
import 'plaza_comments_sheet.dart';
import 'plaza_provider.dart';
import '../profile/widgets/avatar_report.dart';
import '../safety/user_blocks.dart';

class PlazaScreen extends ConsumerStatefulWidget {
  final String? initialActivityId;
  final bool initialOpenComments;

  const PlazaScreen({
    super.key,
    this.initialActivityId,
    this.initialOpenComments = false,
  });

  @override
  ConsumerState<PlazaScreen> createState() => _PlazaScreenState();
}

class _PlazaScreenState extends ConsumerState<PlazaScreen>
    with SingleTickerProviderStateMixin {
  // Owner 2026-11-18: "Friends tab first".
  String _board = 'following';
  String _period = 'weekly';
  bool _askedPush = true;

  Color? _cosmeticColor(dynamic value) {
    if (value is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
      return null;
    }
    return Color(int.parse(value.substring(1), radix: 16) | 0xff000000);
  }

  @override
  void initState() {
    super.initState();
    _checkPushPrompt();
    final activityId = widget.initialActivityId;
    if (widget.initialOpenComments && activityId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openComments(activityId);
      });
    }
  }

  void _openComments(String activityId) {
    showPlazaComments(
      context,
      activityId: activityId,
      onCountChanged: (count) => ref
          .read(plazaFeedProvider.notifier)
          .setCommentCount(activityId, count),
    );
  }

  void _openProfile(String? handle, String? userId) {
    final key = (handle != null && handle.isNotEmpty) ? handle : userId;
    if (key == null || key.isEmpty) return;
    context.push('/profile/${Uri.encodeComponent(key)}');
  }

  Future<void> _checkPushPrompt() async {
    final push = ref.read(pushServiceProvider);
    final asked = await push.hasAskedPermission();
    if (mounted) {
      setState(() {
        _askedPush = asked;
      });
    }
  }

  Future<void> _reloadFeed() =>
      ref.read(plazaFeedProvider.notifier).loadFeed(reset: true);

  @override
  Widget build(BuildContext context) {
    final standingsKey = '$_board:$_period';
    final standingsAsync = ref.watch(plazaStandingsProvider(standingsKey));
    final feedAsync = ref.watch(plazaFeedProvider);
    final user = ref.watch(authProvider).user;
    // Plan 133 WP-2: hide explorers you blocked.
    final blocked = ref.watch(blockedUserIdsProvider);
    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          final canPop = Navigator.of(context).canPop();
          return PageTutorialHost(
            page: TutorialPage.plaza,
            stepsBuilder: (ctx) =>
                buildPageTutorialSteps(ctx, TutorialPage.plaza),
            child: Scaffold(
              backgroundColor: PixelPalette.paper,
              body: DitherBackground(
                top: PixelPalette.paper,
                bottom: PixelPalette.parchment,
                child: Column(
                  children: [
                    PixelAppBar(
                      title: 'Plaza',
                      onBack: canPop
                          ? () => Navigator.of(context).maybePop()
                          : null,
                      actions: [
                        const TutorialHelpButton(page: TutorialPage.plaza),
                        SizedBox(width: grid.px(2)),
                        PixelIconButton(
                          key: const ValueKey('plaza_refresh'),
                          icon: PlazaArt.refresh,
                          semanticLabel: 'Refresh Plaza',
                          onPressed: () {
                            ref.invalidate(
                                plazaStandingsProvider(standingsKey));
                            _reloadFeed();
                          },
                        ),
                      ],
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        color: PixelPalette.green,
                        backgroundColor: PixelPalette.parchment,
                        onRefresh: () async {
                          ref.invalidate(plazaStandingsProvider(standingsKey));
                          await _reloadFeed();
                        },
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            grid.gutter,
                            grid.px(3),
                            grid.gutter,
                            grid.px(8) + MediaQuery.paddingOf(context).bottom,
                          ),
                          children: [
                            if (!_askedPush && user != null) ...[
                              _alerts(context, grid),
                              SizedBox(height: grid.px(3)),
                            ],
                            _actionBar(context, grid),
                            const SizedBox(height: 12),
                            _controls(context, grid),
                            const SizedBox(height: 12),
                            standingsAsync.when(
                              loading: () => const Center(
                                  child:
                                      PixelLoader(label: 'Loading standings')),
                              error: (err, _) => _standingsError(
                                context,
                                grid,
                                'Standings unavailable: $err',
                                () => ref.invalidate(
                                    plazaStandingsProvider(standingsKey)),
                                retryKey: const ValueKey('plaza_retry'),
                              ),
                              data: (data) => _standings(context, grid, data),
                            ),
                            const SizedBox(height: 12),
                            feedAsync.when(
                              loading: () => PixelPanel(
                                style: PixelBoxStyle.parchment,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const PixelSectionTitle(
                                      'Live explorer activity',
                                      icon: DesignerArt.navExplore,
                                    ),
                                    SizedBox(height: grid.px(3)),
                                    const Center(
                                      child: PixelLoader(
                                          label: 'Loading activity'),
                                    ),
                                  ],
                                ),
                              ),
                              error: (err, _) => _standingsError(
                                context,
                                grid,
                                'No recent activity to display.',
                                _reloadFeed,
                                retryKey: const ValueKey('plaza_feed_retry'),
                              ),
                              data: (allActivities) {
                                final activities = [
                                  for (final a in allActivities)
                                    if (a.actorId == null ||
                                        !blocked.contains(a.actorId))
                                      a,
                                ];
                                if (activities.isEmpty) {
                                  return PixelPanel(
                                    style: PixelBoxStyle.parchment,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const PixelSectionTitle(
                                          'Live explorer activity',
                                          icon: DesignerArt.navExplore,
                                          value: '0',
                                          valueColor: PixelPalette.greenDark,
                                        ),
                                        SizedBox(height: grid.px(2)),
                                        _board == 'following'
                                            ? const PixelEmptyState(
                                                key: ValueKey(
                                                    'plaza_friends_empty'),
                                                icon: DesignerArt.navProfile,
                                                title: 'No friends yet',
                                                message:
                                                    'Follow travelers to see their quests here. Tap Find people.',
                                              )
                                            : const PixelEmptyState(
                                                key: ValueKey(
                                                    'plaza_feed_empty'),
                                                icon: DesignerArt.navExplore,
                                                title: 'No activities yet',
                                                message:
                                                    'No activities found. Explore quests to appear on the Plaza!',
                                              ),
                                      ],
                                    ),
                                  );
                                }
                                return PixelPanel(
                                  style: PixelBoxStyle.parchment,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      PixelSectionTitle(
                                        'Live explorer activity',
                                        icon: DesignerArt.navExplore,
                                        value: '${activities.length}',
                                        valueColor: PixelPalette.greenDark,
                                      ),
                                      SizedBox(height: grid.px(1)),
                                      for (var i = 0;
                                          i < activities.length;
                                          i++) ...[
                                        if (i > 0)
                                          Container(
                                            height: grid.unit,
                                            color: PixelPalette.paperDim,
                                          ),
                                        _activity(context, grid, activities[i]),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _alerts(BuildContext context, PixelGrid grid) {
    return PixelPanel(
      style: PixelBoxStyle.gold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PixelSectionTitle(
            'Turn on Plaza alerts',
            icon: DesignerArt.notifBell,
          ),
          SizedBox(height: grid.px(1)),
          Text(
            'Know immediately when someone passes your rank.',
            style: PixelType.body(context, color: PixelPalette.goldDeep),
          ),
          SizedBox(height: grid.px(2)),
          Wrap(
            spacing: grid.px(2),
            runSpacing: grid.px(2),
            children: [
              PixelButton(
                key: const ValueKey('plaza_alerts_on'),
                label: 'Turn on',
                onPressed: () async {
                  final granted = await ref
                      .read(pushServiceProvider)
                      .requestPermissionAndRegister();
                  if (!mounted || !context.mounted) return;
                  setState(() {
                    _askedPush = true;
                  });
                  showPixelToast(
                    context,
                    granted ? 'Alerts enabled!' : 'Notifications declined',
                  );
                },
              ),
              PixelButton(
                key: const ValueKey('plaza_alerts_not_now'),
                label: 'Not now',
                variant: PixelButtonVariant.secondary,
                onPressed: () {
                  setState(() {
                    _askedPush = true;
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Plan 131 C.2: Laro boards and Find people sit side by side above the
  /// switches instead of two full-width buttons under the standings.
  Widget _actionBar(BuildContext context, PixelGrid grid) {
    return Row(
      children: [
        Expanded(
          child: PixelButton(
            // Plan 77: the AR mini-game boards.
            key: const ValueKey('plaza_laro_boards'),
            label: 'Laro boards',
            variant: PixelButtonVariant.secondary,
            compact: true,
            expand: true,
            onPressed: () => context.push('/laro'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: PixelButton(
            key: const ValueKey('plaza_find_people'),
            label: 'Find people',
            variant: PixelButtonVariant.secondary,
            compact: true,
            expand: true,
            onPressed: () => context.push('/plaza/people'),
          ),
        ),
      ],
    );
  }

  static const _boards = ['following', 'everyone', 'town'];
  static const _feedScopes = ['following', 'mixed', 'town'];
  static const _periods = ['weekly', 'all_time'];

  /// Plan 131 C.2: scope and period are two [PixelSegmented] switches.
  Widget _controls(BuildContext context, PixelGrid grid) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FitPixelSegmented(
          key: const ValueKey('plaza_scope_segmented'),
          items: const ['Friends', 'Everyone', 'My Town'],
          selectedIndex: _boards.indexOf(_board),
          onChanged: (i) {
            setState(() => _board = _boards[i]);
            ref.read(plazaFeedProvider.notifier).setScope(_feedScopes[i]);
          },
        ),
        const SizedBox(height: 8),
        FitPixelSegmented(
          key: const ValueKey('plaza_period_segmented'),
          items: const ['This Week', 'All Time'],
          selectedIndex: _periods.indexOf(_period),
          onChanged: (i) => setState(() => _period = _periods[i]),
        ),
      ],
    );
  }

  Widget _standingsError(
    BuildContext context,
    PixelGrid grid,
    String message,
    VoidCallback retry, {
    Key? retryKey,
  }) {
    return PixelPanel(
      style: PixelBoxStyle.red,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: PixelType.body(context, color: PixelPalette.white),
          ),
          SizedBox(height: grid.px(2)),
          Align(
            alignment: Alignment.centerRight,
            child: PixelButton(
              key: retryKey,
              label: 'Retry',
              onPressed: retry,
            ),
          ),
        ],
      ),
    );
  }

  Widget _standings(
      BuildContext context, PixelGrid grid, Map<String, dynamic> data) {
    final podiumRaw = data['podium'] as List<dynamic>? ?? [];
    final podiumFromApi = podiumRaw
        .map((e) => StandingEntryModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final entriesRaw = data['entries'] as List<dynamic>? ?? [];
    final entries = entriesRaw
        .map((e) => StandingEntryModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final meRaw = data['me'] as Map<String, dynamic>?;
    final me = meRaw != null ? StandingEntryModel.fromJson(meRaw) : null;

    if (data['reason'] == 'NO_HOME_TOWN') {
      // My Town follows the town you say you are from, not where you played.
      return PixelPanel(
        key: const ValueKey('plaza_no_home_town'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PixelSectionTitle(
              'Which town are you from?',
              icon: DesignerArt.spotMarker,
            ),
            SizedBox(height: grid.px(1)),
            Text(
              'Set your home town to compete with explorers from there, wherever you travel.',
              style: PixelType.body(context, color: PixelPalette.slate),
            ),
            SizedBox(height: grid.px(2)),
            Align(
              alignment: Alignment.centerRight,
              child: PixelButton(
                key: const ValueKey('plaza_set_home_town'),
                label: 'Set home town',
                onPressed: () async {
                  if (await showHomeTownPicker(context, ref)) {
                    ref.invalidate(plazaStandingsProvider('$_board:$_period'));
                  }
                },
              ),
            ),
          ],
        ),
      );
    }

    final podium = (podiumFromApi.isNotEmpty
            ? podiumFromApi
            : entries.where((e) => e.rank >= 1 && e.rank <= 3).toList())
      ..sort((a, b) => a.rank.compareTo(b.rank));
    final podiumRanks = podium.map((e) => e.rank).toSet();
    final rest = entries.where((e) => !podiumRanks.contains(e.rank)).toList();

    // Plan 131 A.3.4 + Handout 135 #39: only empty when both podium and entries are empty.
    if (podium.isEmpty && rest.isEmpty && me == null) {
      return PixelPanel(
        style: PixelBoxStyle.parchment,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PixelSectionTitle(
              'Standings',
              icon: DesignerArt.plazaTrophy,
              value: '0',
              valueColor: PixelPalette.greenDark,
            ),
            SizedBox(height: grid.px(1)),
            const PixelEmptyState(
              key: ValueKey('plaza_standings_empty'),
              icon: DesignerArt.plazaTrophy,
              title: 'No standings yet',
              message: 'Finish a quest to put your name on the board.',
            ),
          ],
        ),
      );
    }

    final totalCount = podium.length + rest.length;

    return PixelPanel(
      style: PixelBoxStyle.parchment,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PixelSectionTitle(
            'Standings',
            icon: DesignerArt.plazaTrophy,
            value: '$totalCount',
            valueColor: PixelPalette.greenDark,
          ),
          SizedBox(height: grid.px(1)),
          if (me != null) ...[
            Padding(
              padding: EdgeInsets.symmetric(vertical: grid.px(2)),
              child: Row(
                children: [
                  PixelChip('#${me.rank}', style: PixelBoxStyle.gold),
                  SizedBox(width: grid.px(2)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          me.displayName,
                          style: PixelType.title(
                            context,
                            color: PixelPalette.greenDark,
                          ),
                        ),
                        Text(
                          '${me.score} pts · ${me.quests} ${me.quests == 1 ? 'quest' : 'quests'}',
                          style: PixelType.body(
                            context,
                            color: PixelPalette.slate,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (me.delta != null)
                    Text(
                      me.delta! > 0
                          ? '+${me.delta}'
                          : (me.delta! < 0 ? '${me.delta}' : '-'),
                      style: PixelType.numbers(
                        context,
                        color: PixelPalette.greenDark,
                      ),
                    ),
                ],
              ),
            ),
            if (podium.isNotEmpty || rest.isNotEmpty)
              Container(height: grid.unit, color: PixelPalette.paperDim),
          ],
          if (podium.isNotEmpty) ...[
            SizedBox(height: grid.px(2)),
            _podium(context, grid, podium),
            SizedBox(height: grid.px(2)),
          ],
          for (var i = 0; i < rest.length; i++) ...[
            Container(height: grid.unit, color: PixelPalette.paperDim),
            _standingRow(context, grid, rest[i]),
          ],
        ],
      ),
    );
  }

  static const _medalStyles = <int, PixelBoxStyle>{
    1: PixelBoxStyle.gold,
    2: PixelBoxStyle.stone,
    3: PixelBoxStyle.wood,
  };

  /// Plan 131 C.2: top three on a gold / silver / bronze podium, ordered
  /// 2 · 1 · 3 so first place stands in the middle.
  Widget _podium(
      BuildContext context, PixelGrid grid, List<StandingEntryModel> top) {
    final byRank = {for (final e in top) e.rank: e};
    final order = [2, 1, 3].where(byRank.containsKey).toList();
    return Row(
      key: const ValueKey('plaza_podium'),
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < order.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _podiumStep(context, grid, byRank[order[i]]!)),
        ],
      ],
    );
  }

  Widget _podiumStep(
      BuildContext context, PixelGrid grid, StandingEntryModel entry) {
    final first = entry.rank == 1;
    final medal = _medalStyles[entry.rank] ?? PixelBoxStyle.slot;
    return GestureDetector(
      key: ValueKey('plaza_standing_${entry.rank}'),
      behavior: HitTestBehavior.opaque,
      onTap:
          entry.isSelf ? null : () => _openProfile(entry.handle, entry.userId),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CosmeticAvatar(
            name: entry.displayName,
            imageUrl: entry.avatarUrl,
            size: first ? 48 : 40,
          ),
          SizedBox(height: grid.px(1)),
          Text(
            entry.displayName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: PixelType.small(
              context,
              color: entry.isSelf ? PixelPalette.greenDark : PixelPalette.ink,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${entry.score} pts',
              style: PixelType.numbers(context, color: PixelPalette.greenDark),
            ),
          ),
          SizedBox(height: grid.px(1)),
          PixelPanel(
            key: ValueKey('plaza_podium_step_${entry.rank}'),
            style: medal.copyWith(corner: 2, shadowPx: 1),
            padding: 1,
            child: SizedBox(
              width: double.infinity,
              height: switch (entry.rank) { 1 => 36.0, 2 => 26.0, _ => 18.0 },
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '#${entry.rank}',
                    style: PixelType.labelSmall(
                      context,
                      color: entry.rank == 1
                          ? PixelPalette.ink
                          : PixelPalette.paper,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _standingRow(
      BuildContext context, PixelGrid grid, StandingEntryModel entry) {
    return GestureDetector(
      key: ValueKey('plaza_standing_${entry.rank}'),
      behavior: HitTestBehavior.opaque,
      onTap:
          entry.isSelf ? null : () => _openProfile(entry.handle, entry.userId),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: grid.px(2)),
        child: Row(
          children: [
            PixelChip('#${entry.rank}', style: PixelBoxStyle.slot),
            SizedBox(width: grid.px(2)),
            CosmeticAvatar(
              name: entry.displayName,
              imageUrl: entry.avatarUrl,
              size: 32,
            ),
            SizedBox(width: grid.px(2)),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.displayName,
                    maxLines: 2,
                    style: PixelType.title(
                      context,
                      color: entry.isSelf
                          ? PixelPalette.greenDark
                          : PixelPalette.ink,
                    ),
                  ),
                  Text(
                    '${entry.homeTown ?? 'Pangasinan'} · ${entry.quests} ${entry.quests == 1 ? 'quest' : 'quests'}',
                    style: PixelType.body(
                      context,
                      color: PixelPalette.slate,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: grid.px(2)),
            Flexible(
              flex: 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${entry.score} pts',
                  style: PixelType.numbers(
                    context,
                    color: PixelPalette.greenDark,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _canBlock(ActivityItemModel activity) {
    final me = ref.read(authProvider).user?.id;
    final actorId = activity.actorId;
    return me != null && actorId != null && actorId.isNotEmpty && actorId != me;
  }

  Widget _activity(
      BuildContext context, PixelGrid grid, ActivityItemModel activity) {
    final formatted = formatActivityText(activity);
    return KeyedSubtree(
      key: ValueKey('plaza_activity_${activity.id}'),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: grid.px(2)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  key: ValueKey('plaza_actor_${activity.id}'),
                  onTap: () => _openProfile(activity.actorHandle, null),
                  child: CosmeticAvatar(
                    name: activity.actorName,
                    imageUrl: activity.actorAvatar,
                    frame: activity.actorCosmetics?['frame']?['asset']
                        as Map<String, dynamic>?,
                    size: grid.px(14),
                  ),
                ),
                SizedBox(width: grid.px(2)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => _openProfile(activity.actorHandle, null),
                        child: Text(
                          activity.actorName,
                          maxLines: 2,
                          style: PixelType.title(
                            context,
                            color: _cosmeticColor(
                                    activity.actorCosmetics?['nameColor']
                                        ?['asset']?['color']) ??
                                PixelPalette.ink,
                          ),
                        ),
                      ),
                      if ((activity.actorCosmetics?['title']?['asset']?['text']
                                  ?.toString() ??
                              '')
                          .isNotEmpty)
                        Text(
                          activity.actorCosmetics!['title']['asset']['text']
                              .toString(),
                          style: PixelType.small(
                            context,
                            color: PixelPalette.slate,
                          ),
                        ),
                      if (activity.displayReasonChip != null) ...[
                        SizedBox(height: grid.px(1)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: PixelChip(
                            activity.displayReasonChip!,
                            style: _activityReasonStyle(activity.reason),
                            textColor:
                                _activityReasonTextColor(activity.reason),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Plan 133 WP-2: block another explorer from their post.
                if (_canBlock(activity))
                  PixelIconButton(
                    key: ValueKey('plaza_block_${activity.id}'),
                    icon: profileMoreIcon,
                    semanticLabel: 'Block ${activity.actorName}',
                    iconHeight: 12,
                    onPressed: () => confirmBlockUser(
                      context,
                      ref,
                      userId: activity.actorId!,
                      displayName: activity.actorName,
                      handle: activity.actorHandle,
                    ),
                  ),
              ],
            ),
            SizedBox(height: grid.px(2)),
            Text(
              formatted.sentence,
              style: PixelType.body(context, color: PixelPalette.wood),
            ),
            if (formatted.pointsBadge != null) ...[
              SizedBox(height: grid.px(1)),
              PixelChip(formatted.pointsBadge!,
                  style: PixelBoxStyle.green, textColor: PixelPalette.white),
            ],
            SizedBox(height: grid.px(2)),
            // v0.3.1: a small cheer heart like Explore's like row.
            // v0.3.8 (owner 2026-11-18, "Comments back"): comments return.
            Row(children: [
              Semantics(
                button: true,
                label: activity.cheeredByMe
                    ? 'Remove cheer, ${activity.cheerCount} cheers'
                    : 'Cheer, ${activity.cheerCount} cheers',
                child: ExcludeSemantics(
                  child: GestureDetector(
                    key: ValueKey('plaza_cheer_${activity.id}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (!activity.cheeredByMe &&
                          GameAudio.instance.buttonSounds.value) {
                        GameAudio.instance.playSfx('cheer');
                      } else {
                        pixelTick(context);
                      }
                      ref
                          .read(plazaFeedProvider.notifier)
                          .toggleCheer(activity.id);
                    },
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minHeight: 48, minWidth: 72),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SpotLikeHeartIcon(
                              liked: activity.cheeredByMe, box: 24),
                          SizedBox(width: grid.px(1)),
                          Text(
                            '${activity.cheerCount}',
                            style: PixelType.numbers(
                              context,
                              color: activity.cheeredByMe
                                  ? PixelPalette.red
                                  : PixelPalette.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: grid.px(3)),
              // Plan 131 C.2: the comments chip sits in a 48 dp hit area.
              Flexible(
                child: GestureDetector(
                  key: ValueKey('plaza_comments_${activity.id}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    pixelTick(context);
                    _openComments(activity.id);
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: 1,
                      child: PixelChip(
                        activity.commentCount == 1
                            ? '1 comment'
                            : '${activity.commentCount} comments',
                        style: PixelBoxStyle.parchment,
                        textColor: PixelPalette.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  static PixelBoxStyle _activityReasonStyle(String reason) {
    switch (reason) {
      case 'following':
        return PixelBoxStyle.green;
      case 'you':
      case 'rival':
      case 'saved_spot':
      case 'popular':
        return PixelBoxStyle.gold;
      default:
        return PixelBoxStyle.slot;
    }
  }

  static Color _activityReasonTextColor(String reason) {
    switch (reason) {
      case 'following':
        return PixelPalette.white;
      case 'you':
      case 'rival':
      case 'saved_spot':
      case 'popular':
        return PixelPalette.ink;
      default:
        return PixelPalette.slate;
    }
  }
}
