import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../cosmetics/widgets/cosmetic_avatar.dart';
import '../../cosmetics/widgets/profile_banner.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/pixel/generated/designer_art.g.dart';
import '../../../core/search/fuzzy_search.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_art.dart';
import '../../../core/pixel/pixel_background.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_frame.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_input.dart';
import '../../../core/pixel/pixel_nav.dart';
import '../../onboarding/page_tutorials.dart';
import '../../../core/pixel/pixel_text_3d.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../spots/models/spot_model.dart';
import '../../spots/providers/spot_discovery_provider.dart';
import '../providers/profile_stats_provider.dart';
import '../providers/user_spots_provider.dart';
import '../showcase.dart';
import '../widgets/avatar_picker.dart';
import '../widgets/avatar_report.dart';
import '../widgets/profile_hub_tabs.dart';
import '../../safety/user_blocks.dart';

const _profileEditIcon = PixelArt('profileEditQuill', [
  '........00..',
  '.......0hh0.',
  '......0hff0.',
  '.....0hff0..',
  '....0hff0...',
  '...0hff0....',
  '..0hff0.....',
  '.0pp00......',
  '.0p0........',
  '.00.........',
  '............',
  '............',
]);

const _profileReceiptIcon = PixelArt('profileReceiptScroll', [
  '..00000000..',
  '.0555555550.',
  '.0500005550.',
  '.0555555550.',
  '.0500000550.',
  '.0555555550.',
  '.0500055550.',
  '.0555555550.',
  '.0505050550.',
  '..0.0.0.0...',
  '............',
  '............',
]);

const _profileBookmarkIcon = PixelArt('profileBookmarkRibbon', [
  '..00000000..',
  '..0hhhhhh0..',
  '..0hffffh0..',
  '..0hffffh0..',
  '..0hffffh0..',
  '..0hffffh0..',
  '..0hffffh0..',
  '..0hff0fh0..',
  '..0hf0.0h0..',
  '..000...00..',
  '............',
  '............',
]);

const _profileCameraIcon = PixelArt('profileCameraPip', [
  '...0000...',
  '.00555500.',
  '0550000550',
  '0506666050',
  '0506006050',
  '0506666050',
  '0550000550',
  '.00000000.',
]);

class ProfileScreen extends ConsumerStatefulWidget {
  final String? username;
  final String? initialTab;
  const ProfileScreen({super.key, this.username, this.initialTab});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isFollowing = false;
  late String _tab;

  /// Owner 2026-11-18 (v0.3.3): filter for the posted spots.
  String _spotFilter = '';

  static String _normalizeTab(String? raw) =>
      switch (raw?.trim().toLowerCase()) {
        'quests' => 'quests',
        'progress' => 'progress',
        'timeline' => 'timeline',
        _ => 'overview',
      };

  @override
  void initState() {
    super.initState();
    _tab = _normalizeTab(widget.initialTab);
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      _tab = _normalizeTab(widget.initialTab);
    }
  }

  void _selectTab(String tab) {
    if (_tab == tab) return;
    setState(() => _tab = tab);
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final base = widget.username != null && widget.username!.isNotEmpty
          ? '/profile/${Uri.encodeComponent(widget.username!)}'
          : '/profile';
      context.go(tab == 'overview' ? base : '$base?tab=$tab');
    }
  }

  Color? _cosmeticColor(dynamic value) {
    if (value is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
      return null;
    }
    return Color(int.parse(value.substring(1), radix: 16) | 0xff000000);
  }

  Map<String, dynamic>? _cosmeticAsset(
      Map<String, dynamic>? cosmetics, String slot) {
    final item = cosmetics?[slot];
    if (item is! Map || item['asset'] is! Map) return null;
    return Map<String, dynamic>.from(item['asset'] as Map);
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(authProvider).user;
    final stats = ref.watch(profileStatsProvider);
    final savedSpotsList =
        ref.watch(boundedSavedSpotsProvider).valueOrNull ?? const <SpotModel>[];
    final memorySavedCount = ref.watch(
      spotDiscoveryProvider.select(
        (s) => s.spots.where((x) => x.saved).length,
      ),
    );

    final isMine = widget.username == null ||
        widget.username == currentUser?.id ||
        widget.username == currentUser?.seedId ||
        (currentUser != null &&
            widget.username == currentUser.handle.replaceFirst('@', ''));

    final displayName = isMine
        ? (currentUser?.displayName ?? 'Juan Dela Cruz')
        : (widget.username ?? 'Pangasinan Explorer');

    final displayHandle = isMine
        ? currentUser?.publicHandle
        : (widget.username != null &&
                !RegExp(r'^usr-[0-9a-f-]+$', caseSensitive: false)
                    .hasMatch(widget.username!.trim())
            ? (widget.username!.trim().startsWith('@')
                ? widget.username!.trim()
                : '@${widget.username!.trim()}')
            : null);
    final cosmetics = isMine ? currentUser?.cosmetics : null;
    // v0.3.10: another explorer's picture (and id, for Report picture).
    final other = isMine
        ? null
        : ref
            .watch(publicAvatarProvider(
                (widget.username ?? '').replaceFirst('@', '')))
            .valueOrNull;
    final canReportPicture = other != null &&
        other.id.isNotEmpty &&
        other.id != currentUser?.id &&
        resolveAvatarUrl(other.avatarUrl) != null;
    // Plan 133 WP-2: a signed-in explorer can block another one.
    final canBlock = currentUser != null &&
        other != null &&
        other.id.isNotEmpty &&
        other.id != currentUser.id;
    final titleAsset = _cosmeticAsset(cosmetics, 'title');
    final nameColorAsset = _cosmeticAsset(cosmetics, 'nameColor');

    final pointsBalance = currentUser?.points ?? stats.pointsBalance;
    final level = currentUser?.explorer?.level ?? ((pointsBalance / 50).floor() + 1);

    // Owner 2026-11-08: bio, 3 equipped badges, home town, Pasaporte, stats,
    // favourite spot and latest journey, from the server.
    final showcaseKey =
        isMine ? '' : (widget.username ?? '').replaceFirst('@', '');
    final showcase = ref.watch(showcaseProvider(showcaseKey)).valueOrNull;
    final earnedBadges = showcase?.badgesEarned ?? 0;

    final savedSpots =
        savedSpotsList.isNotEmpty ? savedSpotsList.length : memorySavedCount;

    // Plan 100 WP-1: your own spots by account id (a wallet account's seed id
    // `wallet:0x…` matched no account, so the list failed to load).
    final targetHandle = isMine
        ? (currentUser?.id ?? '')
        : (widget.username ?? '').replaceFirst('@', '');
    final userSpotsAsync = targetHandle.isNotEmpty
        ? ref.watch(userSpotsProvider(targetHandle))
        : const AsyncValue<List<SpotModel>>.data([]);

    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          final canPop = Navigator.of(context).canPop();
          return PageTutorialHost(
            page: TutorialPage.profile,
            suppressed: !isMine,
            stepsBuilder: (ctx) =>
                buildPageTutorialSteps(ctx, TutorialPage.profile),
            child: Scaffold(
              backgroundColor: PixelPalette.paper,
              body: DitherBackground(
                top: PixelPalette.paper,
                bottom: PixelPalette.parchment,
                child: Column(
                  children: [
                    PixelAppBar(
                      title: isMine ? 'Passport' : 'Profile',
                      isTab: isMine,
                      onBack: canPop && !isMine
                          ? () => Navigator.of(context).maybePop()
                          : null,
                      actions: [
                        if (isMine)
                          const TutorialHelpButton(page: TutorialPage.profile),
                        if (canReportPicture || canBlock)
                          PixelIconButton(
                            key: const ValueKey('profile_more'),
                            icon: profileMoreIcon,
                            semanticLabel: 'More',
                            iconHeight: 12,
                            onPressed: () => _moreMenu(context, other.id,
                                canReportPicture: canReportPicture,
                                canBlock: canBlock,
                                displayName: displayName),
                          ),
                        if (isMine)
                          PixelIconButton(
                            icon: DesignerArt.navSettings,
                            semanticLabel: 'Explorer Settings',
                            iconHeight: 24,
                            onPressed: () => context.push('/settings'),
                          ),
                      ],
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
                        _identity(
                          context,
                          grid,
                          isMine,
                          displayName,
                          displayHandle,
                          currentUser,
                          other?.avatarUrl,
                          cosmetics,
                          titleAsset,
                          nameColorAsset,
                          level,
                          pointsBalance,
                          savedSpots,
                        ),
                        SizedBox(height: grid.px(3)),
                        _tabBar(context, grid),
                        if (_tab == 'overview') ...[
                          if (showcase != null) ...[
                            SizedBox(height: grid.px(3)),
                            ProfileShowcaseSection(
                              showcase: showcase,
                              isMine: isMine,
                              earnedBadges: earnedBadges,
                              onTapQuests: () => _selectTab('quests'),
                            ),
                          ],
                          SizedBox(height: grid.px(4)),
                          _postedDestinations(
                            context,
                            grid,
                            isMine,
                            targetHandle,
                            userSpotsAsync,
                          ),
                        ] else if (_tab == 'quests') ...[
                          SizedBox(height: grid.px(3)),
                          ProfileQuestsTab(
                            targetHandle: targetHandle,
                            isMine: isMine,
                            userSpotsAsync: userSpotsAsync,
                          ),
                        ] else if (_tab == 'progress') ...[
                          SizedBox(height: grid.px(3)),
                          ProfileProgressTab(
                            targetKey: isMine ? '' : targetHandle,
                            isMine: isMine,
                          ),
                        ] else ...[
                          SizedBox(height: grid.px(3)),
                          ProfileTimelineTab(targetHandle: targetHandle),
                        ],
                      ],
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

  /// Plan 137 WP3: flat tab strip with a single dark-green selected underline
  /// instead of a second dark-wood box with four framed cells.
  Widget _tabBar(BuildContext context, PixelGrid grid) {
    final tabs = [
      ('overview', tr(context, en: 'Overview', tl: 'Buod')),
      ('quests', tr(context, en: 'Quests', tl: 'Quests')),
      ('progress', tr(context, en: 'Progress', tl: 'Progreso')),
      ('timeline', tr(context, en: 'Timeline', tl: 'Tala')),
    ];
    return DecoratedBox(
      key: const ValueKey('profile_hub_tabs'),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: PixelPalette.stone, width: 1.5),
        ),
      ),
      child: Row(
        children: [
          for (final (key, label) in tabs)
            Expanded(
              child: Semantics(
                button: true,
                selected: _tab == key,
                label: label,
                child: ExcludeSemantics(
                  child: GestureDetector(
                    key: ValueKey('profile_tab_$key'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      pixelTick(context);
                      _selectTab(key);
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: _tab == key
                              ? const Border(
                                  bottom: BorderSide(
                                    color: PixelPalette.greenDark,
                                    width: 3,
                                  ),
                                )
                              : null,
                        ),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: PixelType.small(
                                  context,
                                  color: _tab == key
                                      ? PixelPalette.greenDark
                                      : PixelPalette.slate,
                                ).copyWith(
                                  fontWeight: _tab == key
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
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

  Widget _identity(
    BuildContext context,
    PixelGrid grid,
    bool isMine,
    String displayName,
    String? displayHandle,
    UserModel? currentUser,
    String? otherAvatarUrl,
    Map<String, dynamic>? cosmetics,
    Map<String, dynamic>? titleAsset,
    Map<String, dynamic>? nameColorAsset,
    int level,
    int pointsBalance,
    int savedSpots,
  ) {
    final nameColor = _cosmeticColor(nameColorAsset?['color']);
    final bannerAsset = _cosmeticAsset(cosmetics, 'banner');
    final frameAsset = _cosmeticAsset(cosmetics, 'frame');
    // A bought panel frame (Plan 104b) dresses the Passport header.
    final frame = isMine
        ? PixelFrameSkin.resolve(
            ref.watch(panelFramePreviewProvider), cosmetics)
        : null;

    final bannerContent = ClipRect(
      child: Stack(
        children: [
          Positioned.fill(
            child: ProfileBanner(
              key: const ValueKey('profile_banner'),
              asset: bannerAsset,
              seed: (cosmetics?['banner'] as Map?)?['seed'] as int?,
              animate: true,
              height: null,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    PixelPalette.ink.withValues(alpha: 0.24),
                    PixelPalette.ink.withValues(alpha: 0.76),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _avatarTile(
                  context,
                  grid,
                  isMine,
                  CosmeticAvatar(
                    name: displayName,
                    imageUrl: isMine ? currentUser?.avatarUrl : otherAvatarUrl,
                    frame: frameAsset,
                    size: 68,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShadowText(
                        displayName,
                        maxLines: 2,
                        style: PixelType.title(
                          context,
                          color: nameColor ?? PixelPalette.paper,
                        ),
                      ),
                      if (displayHandle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          displayHandle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PixelType.small(
                            context,
                            color: PixelPalette.cream,
                          ),
                        ),
                      ],
                      if ((titleAsset?['text']?.toString() ?? '')
                          .isNotEmpty) ...[
                        const SizedBox(height: 4),
                        PixelPanel(
                          style: PixelBoxStyle.gold.copyWith(
                            corner: 2,
                            shadowPx: 0,
                          ),
                          padding: 1,
                          child: Text(
                            titleAsset!['text'].toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PixelType.small(context),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          PixelChip(
                            'Level $level Explorer',
                            style: PixelBoxStyle.green,
                            textColor: PixelPalette.white,
                          ),
                          MjdqChip(pointsBalance, idleSpin: true),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final actionRibbon = Container(
      decoration: BoxDecoration(
        color: PixelPalette.ink.withValues(alpha: 0.72),
        border: Border(
          top: BorderSide(
            color: PixelPalette.paper.withValues(alpha: 0.18),
            width: 1,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: isMine
          ? Wrap(
              key: const ValueKey('profile_compact_actions'),
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PixelButton(
                  key: const ValueKey('profile_customize'),
                  label: tr(context, en: 'Edit', tl: 'I-edit'),
                  icon: _profileEditIcon,
                  compact: true,
                  variant: PixelButtonVariant.secondary,
                  style: PixelBoxStyle.quietPaper,
                  textColor: PixelPalette.greenDark,
                  onPressed: () => context.push('/settings/appearance'),
                ),
                // Plan 62: the season/year story.
                PixelButton(
                  key: const ValueKey('profile_recap'),
                  label: 'Recap',
                  icon: DesignerArt.plazaTrophy,
                  compact: true,
                  variant: PixelButtonVariant.secondary,
                  style: PixelBoxStyle.quietPaper,
                  textColor: PixelPalette.greenDark,
                  onPressed: () => context.push('/recap'),
                ),
                Tooltip(
                  message: tr(context,
                      en: 'Transactions & Receipts',
                      tl: 'Mga Transaksyon at Resibo'),
                  child: PixelIconButton(
                    key: const ValueKey('profile_transactions'),
                    icon: _profileReceiptIcon,
                    semanticLabel: tr(context,
                        en: 'Transactions & Receipts',
                        tl: 'Mga Transaksyon at Resibo'),
                    style: PixelBoxStyle.quietPaper,
                    compact: true,
                    onPressed: () => context.push('/transactions'),
                  ),
                ),
                Tooltip(
                  message: tr(context,
                      en: 'Saved places', tl: 'Naka-save na lugar'),
                  child: PixelIconButton(
                    key: const ValueKey('profile_saved'),
                    icon: _profileBookmarkIcon,
                    semanticLabel: tr(context,
                        en: 'Saved places', tl: 'Naka-save na lugar'),
                    style: PixelBoxStyle.quietPaper,
                    compact: true,
                    badge: savedSpots > 0 ? '$savedSpots' : null,
                    onPressed: () => context.push('/saved'),
                  ),
                ),
              ],
            )
          : Align(
              alignment: Alignment.centerLeft,
              child: PixelButton(
                key: const ValueKey('profile_follow'),
                label: _isFollowing ? 'Following' : 'Follow',
                compact: true,
                onPressed: () {
                  setState(() => _isFollowing = !_isFollowing);
                  showPixelToast(
                    context,
                    _isFollowing
                        ? 'Now following $displayName.'
                        : 'Unfollowed $displayName.',
                  );
                },
              ),
            ),
    );

    final cardBody = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        bannerContent,
        actionRibbon,
      ],
    );

    if (frame != null) {
      return PixelFramedPanel(
        key: const ValueKey('profile_header_frame'),
        skin: frame,
        child: cardBody,
      );
    }
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: PixelPalette.ink, width: 2.5),
        boxShadow: const [
          BoxShadow(color: PixelPalette.ink, offset: Offset(0, 3)),
        ],
      ),
      child: cardBody,
    );
  }

  /// v0.3.10 (owner): another explorer's "more" menu.
  void _moreMenu(BuildContext context, String userId,
      {required bool canReportPicture,
      required bool canBlock,
      required String displayName}) {
    void close() => Navigator.of(context, rootNavigator: true).pop();
    showPixelDialog<void>(
      context: context,
      title: tr(context, en: 'More', tl: 'Iba pa'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canReportPicture)
            PixelButton(
              key: const ValueKey('profile_report_picture'),
              label:
                  tr(context, en: 'Report picture', tl: 'I-report ang larawan'),
              variant: PixelButtonVariant.secondary,
              expand: true,
              onPressed: () {
                close();
                showReportAvatar(context, ref, userId);
              },
            ),
          // Plan 133 WP-2.
          if (canBlock) ...[
            if (canReportPicture) const SizedBox(height: 8),
            PixelButton(
              key: const ValueKey('profile_block_user'),
              label: tr(context, en: 'Block explorer', tl: 'I-block'),
              variant: PixelButtonVariant.danger,
              expand: true,
              onPressed: () {
                close();
                confirmBlockUser(context, ref,
                    userId: userId, displayName: displayName);
              },
            ),
          ],
        ],
      ),
      actions: [
        PixelButton(
          label: tr(context, en: 'Close', tl: 'Isara'),
          variant: PixelButtonVariant.ghost,
          onPressed: close,
        ),
      ],
    );
  }

  /// v0.3.10 (team review): tap your own avatar to take, choose or remove
  /// a profile picture.
  Widget _avatarTile(
      BuildContext context, PixelGrid grid, bool isMine, Widget tile) {
    if (!isMine) return tile;
    return Semantics(
      button: true,
      label: tr(context,
          en: 'Change profile picture', tl: 'Palitan ang larawan sa profile'),
      child: GestureDetector(
        key: const ValueKey('profile_avatar_edit'),
        behavior: HitTestBehavior.opaque,
        onTap: () => showAvatarOptions(context, ref),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            tile,
            Positioned(
              right: -2,
              bottom: -2,
              child: ExcludeSemantics(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: PixelPalette.sun,
                    border: Border.all(color: PixelPalette.ink, width: 2),
                  ),
                  child: const Center(
                    child: PixelIconFit(_profileCameraIcon, box: 12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _postedDestinations(
    BuildContext context,
    PixelGrid grid,
    bool isMine,
    String targetHandle,
    AsyncValue<List<SpotModel>> userSpotsAsync,
  ) {
    // v0.3: one panel for the section, plain rows inside.
    return PixelPanel(
      style: PixelBoxStyle.parchment,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                // Owner 2026-11-18 (v0.3.3): no count.
                child: PixelSectionTitle('Posted spots'),
              ),
              if (isMine)
                PixelButton(
                  key: const ValueKey('profile_post_spot'),
                  label: '+ Post Spot',
                  onPressed: () => context.push('/map/add-spot'),
                ),
            ],
          ),
          SizedBox(height: grid.px(2)),
          userSpotsAsync.when(
            loading: () => KeyedSubtree(
              key: const ValueKey('profile_spots_loading'),
              child: Center(
                child: Text(
                  'Loading destinations...',
                  style: PixelType.body(context, color: PixelPalette.slate),
                ),
              ),
            ),
            error: (_, __) => KeyedSubtree(
              key: const ValueKey('profile_spots_error'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Unable to load destinations.',
                    style: PixelType.body(context, color: PixelPalette.slate),
                  ),
                  SizedBox(height: grid.px(2)),
                  PixelButton(
                    key: const ValueKey('profile_spots_retry'),
                    label: 'RETRY',
                    variant: PixelButtonVariant.secondary,
                    onPressed: () =>
                        ref.invalidate(userSpotsProvider(targetHandle)),
                  ),
                ],
              ),
            ),
            data: (userSpots) {
              if (userSpots.isEmpty) {
                // v0.3.10 (team review): no second post button here; the
                // header already has + Post Spot.
                return Text(
                  key: const ValueKey('profile_no_spots'),
                  isMine
                      ? tr(context,
                          en:
                              'No spots posted yet. Your hidden finds in Pangasinan will show here.',
                          tl:
                              'Wala ka pang na-post na lugar. Dito lalabas ang mga natuklasan mo sa Pangasinan.')
                      : tr(context,
                          en: 'No spots posted yet by this explorer.',
                          tl: 'Wala pang na-post na lugar ang explorer na ito.'),
                  style: PixelType.body(context, color: PixelPalette.slate),
                );
              }
              final shown = FuzzySearch.filter(
                userSpots,
                _spotFilter,
                (s) => [s.name, s.municipality, s.category, ...s.tags],
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Owner 2026-11-18 (v0.3.3): filters as you type and
                  // tolerates spelling mistakes; empty shows them all.
                  PixelTextField(
                    key: const ValueKey('profile_spots_filter'),
                    label: tr(context, en: 'Filter', tl: 'Salain'),
                    hint: tr(context,
                        en: 'Name, town or tag', tl: 'Pangalan, bayan o tag'),
                    textInputAction: TextInputAction.search,
                    onChanged: (v) => setState(() => _spotFilter = v),
                  ),
                  SizedBox(height: grid.px(2)),
                  if (shown.isEmpty)
                    Padding(
                      key: const ValueKey('profile_spots_no_match'),
                      padding: EdgeInsets.symmetric(vertical: grid.px(2)),
                      child: Text(
                        tr(context,
                            en: 'No posted spot matches "$_spotFilter".',
                            tl: 'Walang tugma sa "$_spotFilter".'),
                        style:
                            PixelType.body(context, color: PixelPalette.slate),
                      ),
                    ),
                  for (final (i, spot) in shown.indexed) ...[
                    if (i > 0)
                      Container(
                          height: grid.unit, color: PixelPalette.paperDim),
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: grid.px(2)),
                      child: _spotCard(context, grid, spot, isMine: isMine),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _spotCard(
    BuildContext context,
    PixelGrid grid,
    SpotModel spot, {
    bool isMine = false,
  }) {
    final photo = spot.imageUrl;
    final hasPhoto = photo != null && photo.trim().isNotEmpty;
    final isFlagged = isMine &&
        (spot.status == 'held' || spot.status == 'hidden_pending_review');
    final flagLabel = spot.status == 'held' ? 'HELD' : 'AUTO-HIDDEN';
    final flagReason = spot.moderationMessages.isNotEmpty
        ? spot.moderationMessages.first
        : (spot.moderationReasons.isNotEmpty
            ? spot.moderationReasons.first.replaceAll('_', ' ')
            : (spot.status == 'held'
                ? 'Needs an update before publishing'
                : 'Under moderator review'));

    return Semantics(
      button: true,
      label: '${spot.name}, ${spot.municipality}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push('/explore/${spot.slug}', extra: spot),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: grid.px(16),
              height: grid.px(16),
              child: ClipRect(
                child: hasPhoto
                    ? Image.network(
                        photo,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _spotFallback(context),
                      )
                    : _spotFallback(context),
              ),
            ),
            SizedBox(width: grid.px(2)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    spot.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PixelType.title(context),
                  ),
                  SizedBox(height: grid.px(0.5)),
                  Text(
                    '${spot.municipality} · ${spot.category.toUpperCase()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        PixelType.small(context, color: PixelPalette.greenDark),
                  ),
                  if (isFlagged) ...[
                    SizedBox(height: grid.px(1)),
                    Wrap(
                      spacing: grid.px(1),
                      runSpacing: grid.px(0.5),
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        PixelChip(
                          flagLabel,
                          style: spot.status == 'held'
                              ? PixelBoxStyle.gold
                              : PixelBoxStyle.red,
                          textColor: spot.status == 'held'
                              ? PixelPalette.ink
                              : PixelPalette.white,
                        ),
                      ],
                    ),
                    SizedBox(height: grid.px(0.5)),
                    Text(
                      flagReason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PixelType.small(
                        context,
                        color: PixelPalette.redDeep,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: grid.px(1)),
            PixelButton(
              label: 'View ›',
              variant: PixelButtonVariant.secondary,
              onPressed: () =>
                  context.push('/explore/${spot.slug}', extra: spot),
            ),
          ],
        ),
      ),
    );
  }

  Widget _spotFallback(BuildContext context) {
    return const DitherBackground(
      top: PixelPalette.greenMid,
      bottom: PixelPalette.green,
    );
  }
}
