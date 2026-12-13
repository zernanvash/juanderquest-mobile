import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_background.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_item_slot.dart';
import '../../../core/pixel/pixel_nav.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/pixel/pixel_text_3d.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/providers/profile_hub_provider.dart';
import '../../profile/showcase.dart';
import '../../profile/widgets/avatar_picker.dart';
import '../../settings/home_town.dart';
import '../../shop/models/cosmetic_item.dart';
import '../../shop/providers/cosmetics_provider.dart';
import '../widgets/cosmetic_avatar.dart';
import 'dressing_room_widgets.dart';

/// Plan 131 B.1: the RPG Dressing Room (Edit Profile / Appearance). A live
/// passport preview on top, then INFO | LOOK | BADGES.
class AppearanceScreen extends ConsumerStatefulWidget {
  const AppearanceScreen({super.key, this.initialTab = 1});

  /// 0 INFO, 1 LOOK, 2 BADGES. `/profile/edit` opens INFO,
  /// `/settings/appearance` opens LOOK.
  final int initialTab;

  @override
  ConsumerState<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends ConsumerState<AppearanceScreen> {
  late int _tab = widget.initialTab.clamp(0, 2);

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(cosmeticsProvider.notifier).load());
  }

  Future<void> _reload() => ref.read(cosmeticsProvider.notifier).load();

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cosmeticsProvider);
    final user = ref.watch(authProvider).user;
    final load = state.loadout;
    final look = DressingLook(
      banner: _owned('banner', load['banner_id'], state),
      frame: _owned('frame', load['frame_id'], state),
      title: _owned('title', load['title_id'], state),
      nameColor: _owned('name_color', load['name_color_id'], state),
    );
    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          final canPop = Navigator.of(context).canPop();
          final tabs = [
            tr(context, en: 'INFO', tl: 'INFO'),
            tr(context, en: 'LOOK', tl: 'ITSURA'),
            tr(context, en: 'BADGES', tl: 'BADGE'),
          ];
          return Scaffold(
            backgroundColor: PixelPalette.paper,
            body: DitherBackground(
              top: PixelPalette.paper,
              bottom: PixelPalette.parchment,
              child: Column(
                children: [
                  PixelAppBar(
                    title: tr(context,
                        en: 'Dressing Room', tl: 'Bihisan ng Profile'),
                    onBack:
                        canPop ? () => Navigator.of(context).maybePop() : null,
                  ),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        grid.gutter,
                        12,
                        grid.gutter,
                        24 + MediaQuery.paddingOf(context).bottom,
                      ),
                      children: [
                        DressingRoomHero(
                          key: const ValueKey('appearance_hero'),
                          user: user,
                          look: look,
                        ),
                        const SizedBox(height: 12),
                        PixelSegmented(
                          key: const ValueKey('appearance_tabs'),
                          items: tabs,
                          selectedIndex: _tab,
                          onChanged: (i) => setState(() => _tab = i),
                        ),
                        const SizedBox(height: 12),
                        switch (_tab) {
                          0 => _InfoTab(user: user),
                          2 => const _BadgesTab(),
                          _ => _lookTab(context, grid, state, look),
                        },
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

  Widget _lookTab(
    BuildContext context,
    PixelGrid grid,
    CosmeticsState state,
    DressingLook look,
  ) {
    if (state.isLoading) {
      return const Center(child: PixelLoader(label: 'Loading cosmetics'));
    }
    if (state.error != null) {
      return PixelPanel(
        style: PixelBoxStyle.red,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Could not load your items',
              style: PixelType.title(context, color: PixelPalette.white),
            ),
            SizedBox(height: grid.px(2)),
            Text(
              state.error!,
              style: PixelType.body(context, color: PixelPalette.cream),
            ),
            SizedBox(height: grid.px(3)),
            Align(
              alignment: Alignment.centerRight,
              child: PixelButton(
                key: const ValueKey('appearance_retry'),
                label: 'Retry',
                onPressed: () => _reload(),
              ),
            ),
          ],
        ),
      );
    }
    const slots = [
      ('banner', 'Banner', 'banner_id'),
      ('frame', 'Avatar frame', 'frame_id'),
      ('title', 'Title', 'title_id'),
      ('name_color', 'Name colour', 'name_color_id'),
    ];
    return PixelPanel(
      key: const ValueKey('appearance_look_panel'),
      style: PixelBoxStyle.parchment,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < slots.length; i++) ...[
            if (i > 0) const DressingDivider(),
            _slotRow(
                context, grid, slots[i].$1, slots[i].$2, slots[i].$3, state),
          ],
        ],
      ),
    );
  }

  Widget _slotRow(
    BuildContext context,
    PixelGrid grid,
    String kind,
    String label,
    String key,
    CosmeticsState state,
  ) {
    final owned = state.owned
        .where((o) => o.item.kind == kind)
        .map((o) => o.item)
        .toList();
    final current = state.loadout[key]?.toString() ?? '';
    final selected = _find(owned, current);
    return DressingInfoRow(
      leading: CosmeticSwatch(kind: kind, item: selected),
      label: label,
      value: selected?.name ?? tr(context, en: 'Default', tl: 'Karaniwan'),
      action: PixelButton(
        key: ValueKey('appearance_${kind}_choose'),
        label: tr(context, en: 'Change', tl: 'Palitan'),
        variant: PixelButtonVariant.secondary,
        compact: true,
        onPressed: () => _choose(context, kind, label, owned, selected),
      ),
    );
  }

  Future<void> _choose(
    BuildContext context,
    String kind,
    String label,
    List<CosmeticItem> owned,
    CosmeticItem? selected,
  ) async {
    await showPixelSheet<void>(
      context: context,
      title: 'Choose $label',
      subtitle: owned.isEmpty
          ? tr(context, en: 'Buy more in the Shop.', tl: 'Bumili pa sa Shop.')
          : null,
      builder: (sheetContext) => CosmeticSwatchGrid(
        kind: kind,
        owned: owned,
        selected: selected,
        onPickNone: () {
          Navigator.of(sheetContext).pop();
          if (selected != null) {
            ref.read(cosmeticsProvider.notifier).equip(selected, clear: true);
          }
        },
        onPick: (item) {
          Navigator.of(sheetContext).pop();
          _equip(item);
        },
      ),
    );
  }

  Future<void> _equip(CosmeticItem item) async {
    final error = await ref.read(cosmeticsProvider.notifier).equip(item);
    if (error != null && mounted) {
      showPixelToast(context, error);
    }
  }

  CosmeticItem? _find(List<CosmeticItem> items, String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  CosmeticItem? _owned(String kind, dynamic id, CosmeticsState s) {
    if (id == null) return null;
    for (final x in s.owned) {
      if (x.item.id == id && x.item.kind == kind) return x.item;
    }
    return null;
  }
}

/// INFO: photo, bio, home town, favourite spot and progress privacy, in one
/// panel.
class _InfoTab extends ConsumerStatefulWidget {
  const _InfoTab({required this.user});

  final UserModel? user;

  @override
  ConsumerState<_InfoTab> createState() => _InfoTabState();
}

class _InfoTabState extends ConsumerState<_InfoTab> {
  bool? _optimisticPublic;
  bool _savingPrivacy = false;
  bool? _optimisticProfilePublic;
  bool _savingProfilePublic = false;

  Future<void> _setProfilePublic(bool value) async {
    setState(() {
      _optimisticProfilePublic = value;
      _savingProfilePublic = true;
    });
    try {
      final saved = await setMyProfilePublic(ref, value);
      if (mounted) setState(() => _optimisticProfilePublic = saved);
    } catch (_) {
      if (!mounted) return;
      setState(() => _optimisticProfilePublic = !value);
      showPixelToast(context, 'Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _savingProfilePublic = false);
    }
  }

  Future<void> _setPublic(bool value) async {
    setState(() {
      _optimisticPublic = value;
      _savingPrivacy = true;
    });
    try {
      final saved = await setProfileProgressPublic(ref, value);
      if (mounted) setState(() => _optimisticPublic = saved);
    } catch (_) {
      if (!mounted) return;
      setState(() => _optimisticPublic = !value);
      showPixelToast(context, 'Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _savingPrivacy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final user = widget.user;
    final showcase = ref.watch(showcaseProvider('')).valueOrNull;
    final homeTown = ref.watch(homeTownProvider).valueOrNull;
    final progress = ref.watch(profileProgressProvider('')).valueOrNull;
    final isPublic = _optimisticPublic ?? progress?.progressPublic ?? false;
    final profilePublic = _optimisticProfilePublic ??
        ref.watch(myProfilePublicProvider).valueOrNull ??
        false;
    final hasPhoto = resolveAvatarUrl(user?.avatarUrl) != null;
    final notSet = tr(context, en: 'Not set', tl: 'Hindi nakatakda');

    return PixelPanel(
      key: const ValueKey('appearance_info_panel'),
      style: PixelBoxStyle.parchment,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DressingInfoRow(
            leading: CosmeticAvatar(
              name: user?.displayName ?? 'Traveler',
              imageUrl: user?.avatarUrl,
              size: 34,
            ),
            label: tr(context, en: 'Profile picture', tl: 'Larawan'),
            value: hasPhoto
                ? tr(context, en: 'Your photo', tl: 'Litrato mo')
                : tr(context, en: 'Your initial', tl: 'Inisyal mo'),
            action: PixelButton(
              key: const ValueKey('appearance_photo_change'),
              label: tr(context, en: 'Change', tl: 'Palitan'),
              variant: PixelButtonVariant.secondary,
              compact: true,
              onPressed: () => showAvatarOptions(context, ref),
            ),
          ),
          const DressingDivider(),
          DressingInfoRow(
            label: tr(context, en: 'Bio', tl: 'Tungkol sa iyo'),
            value: showcase?.bio ??
                tr(context,
                    en: 'Add a short line about you',
                    tl: 'Magdagdag ng maikling linya'),
            valueLines: 3,
            action: PixelButton(
              key: const ValueKey('appearance_bio_edit'),
              label: tr(context, en: 'Edit', tl: 'Baguhin'),
              variant: PixelButtonVariant.secondary,
              compact: true,
              onPressed: () => showBioEditor(context, ref, showcase?.bio),
            ),
          ),
          const DressingDivider(),
          DressingInfoRow(
            label: tr(context, en: 'Home town', tl: 'Sariling bayan'),
            value: homeTown?.town ?? notSet,
            action: PixelButton(
              key: const ValueKey('appearance_home_town'),
              label: tr(context, en: 'Change', tl: 'Palitan'),
              variant: PixelButtonVariant.secondary,
              compact: true,
              onPressed: () => showHomeTownPicker(context, ref),
            ),
          ),
          const DressingDivider(),
          DressingInfoRow(
            label: tr(context, en: 'Favorite spot', tl: 'Paborito ko'),
            value: showcase?.favorite?.name ?? notSet,
            action: PixelButton(
              key: const ValueKey('appearance_favorite'),
              label: tr(context, en: 'Change', tl: 'Palitan'),
              variant: PixelButtonVariant.secondary,
              compact: true,
              onPressed: () => showFavoritePicker(context, ref),
            ),
          ),
          const DressingDivider(),
          DressingInfoRow(
            label:
                tr(context, en: 'Public profile', tl: 'Pampublikong profile'),
            value: profilePublic
                ? tr(context,
                    en: 'You appear in the Plaza and can comment',
                    tl: 'Makikita ka sa Plaza at puwedeng mag-comment')
                : tr(context,
                    en: 'Private: turn on to comment in the Plaza',
                    tl: 'Pribado: i-on para mag-comment sa Plaza'),
            action: PixelSwitch(
              key: const ValueKey('appearance_profile_public'),
              value: profilePublic,
              semanticLabel: 'Public profile',
              onChanged: _savingProfilePublic ? (_) {} : _setProfilePublic,
            ),
          ),
          const DressingDivider(),
          DressingInfoRow(
            label:
                tr(context, en: 'Public progress', tl: 'Pampublikong progreso'),
            value: isPublic
                ? tr(context,
                    en: 'Others can see your quests',
                    tl: 'Nakikita ng iba ang quests mo')
                : tr(context,
                    en: 'Only you see your quests',
                    tl: 'Ikaw lang ang nakakakita'),
            action: PixelSwitch(
              key: const ValueKey('appearance_progress_public'),
              value: isPublic,
              semanticLabel: 'Public progress',
              onChanged: _savingPrivacy ? (_) {} : _setPublic,
            ),
          ),
          SizedBox(height: grid.px(1)),
        ],
      ),
    );
  }
}

/// BADGES: the three equipped slots, the equip picker and the Badge Case.
class _BadgesTab extends ConsumerWidget {
  const _BadgesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid = PixelGrid.of(context);
    final showcase = ref.watch(showcaseProvider('')).valueOrNull;
    final badges = showcase?.badges ?? const <ShowcaseBadge>[];
    void equip() =>
        showBadgePicker(context, ref, [for (final b in badges) b.id]);
    return PixelPanel(
      key: const ValueKey('appearance_badges_panel'),
      style: PixelBoxStyle.wood,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PixelSectionTitle(
            'Equipped badges',
            colors: PixelText3DColors.cream,
          ),
          SizedBox(height: grid.px(2)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) SizedBox(width: grid.px(1)),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PixelItemSlot(
                        key: ValueKey('appearance_badge_slot_$i'),
                        icon: showcaseMedal,
                        size: 56,
                        filled: i < badges.length,
                        showAddBadge: i >= badges.length,
                        semanticLabel: i < badges.length
                            ? badges[i].title
                            : 'Empty badge slot',
                        onTap: equip,
                      ),
                      SizedBox(height: grid.px(1)),
                      Text(
                        i < badges.length ? badges[i].title : '+ Equip',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: PixelType.small(
                          context,
                          color: i < badges.length
                              ? PixelPalette.sunLight
                              : PixelPalette.cream,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: grid.px(3)),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: grid.px(2),
            runSpacing: grid.px(2),
            children: [
              PixelButton(
                key: const ValueKey('appearance_badges_equip'),
                label: tr(context, en: 'Equip badges', tl: 'Isuot ang badge'),
                compact: true,
                onPressed: equip,
              ),
              PixelButton(
                key: const ValueKey('appearance_badge_case'),
                label: tr(context,
                    en: 'Open Badge Case ›', tl: 'Buksan ang Badge Case ›'),
                variant: PixelButtonVariant.secondary,
                compact: true,
                onPressed: () => context.push('/profile/badges'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
