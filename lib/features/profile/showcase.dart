import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_language.dart';
import '../../core/pixel/generated/pixel_palette.g.dart';
import '../../core/pixel/pixel_art.dart';
import '../../core/pixel/pixel_box.dart';
import '../../core/pixel/pixel_controls.dart';
import '../../core/pixel/pixel_feedback.dart';
import '../../core/pixel/pixel_grid.dart';
import '../../core/pixel/pixel_item_slot.dart';
import '../../core/pixel/pixel_text_3d.dart';
import '../../core/pixel/pixel_text.dart';
import '../auth/providers/auth_provider.dart';
import '../spots/providers/spot_discovery_provider.dart';

/// Profile showcase (owner 2026-11-08: "add bio, 3 badges equipped" + home
/// town, Pasaporte, explorer stats, latest journey and a favourite spot).

class ShowcaseBadge {
  final String id, title, description;
  const ShowcaseBadge(
      {required this.id, required this.title, this.description = ''});
  factory ShowcaseBadge.fromJson(Map<String, dynamic> j) => ShowcaseBadge(
        id: '${j['id']}',
        title: '${j['title'] ?? j['id']}',
        description: '${j['description'] ?? ''}',
      );
}

class JourneyStop {
  final String title;
  final String? municipality;
  final DateTime? at;
  const JourneyStop({required this.title, this.municipality, this.at});
  factory JourneyStop.fromJson(Map<String, dynamic> j) => JourneyStop(
        title: '${j['title'] ?? 'Quest'}',
        municipality: j['municipality'] as String?,
        at: DateTime.tryParse('${j['at']}'),
      );
}

class FavoriteSpot {
  final String id, slug, name, municipality;
  const FavoriteSpot(
      {required this.id,
      required this.slug,
      required this.name,
      required this.municipality});
  factory FavoriteSpot.fromJson(Map<String, dynamic> j) => FavoriteSpot(
        id: '${j['id']}',
        slug: '${j['slug'] ?? j['id']}',
        name: '${j['name'] ?? ''}',
        municipality: '${j['municipality'] ?? ''}',
      );
}

class ProfileShowcase {
  final String? bio;
  final String? homeTown;
  final List<ShowcaseBadge> badges;
  final FavoriteSpot? favorite;
  final int quests, spotsPosted, trails, badgesEarned;
  final int? bestWeeklyRank;
  final List<String> townsVisited;
  final int townsTotal;
  final List<JourneyStop> journey;

  const ProfileShowcase({
    this.bio,
    this.homeTown,
    this.badges = const [],
    this.favorite,
    this.quests = 0,
    this.spotsPosted = 0,
    this.trails = 0,
    this.badgesEarned = 0,
    this.bestWeeklyRank,
    this.townsVisited = const [],
    this.townsTotal = 48,
    this.journey = const [],
  });

  factory ProfileShowcase.fromJson(Map<String, dynamic> j) {
    final stats = j['stats'] is Map
        ? Map<String, dynamic>.from(j['stats'] as Map)
        : const <String, dynamic>{};
    final pas = j['pasaporte'] is Map
        ? Map<String, dynamic>.from(j['pasaporte'] as Map)
        : const <String, dynamic>{};
    int n(Object? v) => v is num ? v.toInt() : 0;
    return ProfileShowcase(
      bio: (j['bio'] as String?)?.trim().isEmpty == true
          ? null
          : j['bio'] as String?,
      homeTown: j['home_municipality'] as String?,
      badges: [
        for (final b in (j['featured_badges'] as List? ?? const []))
          if (b is Map) ShowcaseBadge.fromJson(Map<String, dynamic>.from(b)),
      ],
      favorite: j['favorite_spot'] is Map
          ? FavoriteSpot.fromJson(
              Map<String, dynamic>.from(j['favorite_spot'] as Map))
          : null,
      quests: n(stats['quests_completed']),
      spotsPosted: n(stats['spots_posted']),
      trails: n(stats['trails_completed']),
      badgesEarned: n(stats['badges_earned']),
      bestWeeklyRank: (stats['best_weekly_rank'] as num?)?.toInt(),
      townsVisited: [
        for (final t in (pas['visited'] as List? ?? const [])) '$t'
      ],
      townsTotal: n(pas['total']) == 0 ? 48 : n(pas['total']),
      journey: [
        for (final s in (j['latest_journey'] as List? ?? const []))
          if (s is Map) JourneyStop.fromJson(Map<String, dynamic>.from(s)),
      ],
    );
  }
}

/// Key: '' for your own profile, else the handle.
final showcaseProvider = FutureProvider.autoDispose
    .family<ProfileShowcase?, String>((ref, handle) async {
  final dio = ref.watch(apiClientProvider).dio;
  final res = await dio.get(handle.isEmpty
      ? '/me/showcase'
      : '/users/${Uri.encodeComponent(handle)}/showcase');
  final data = res.data is Map ? res.data['data'] : null;
  return data is Map
      ? ProfileShowcase.fromJson(Map<String, dynamic>.from(data))
      : null;
});

/// Server badges: what you earned and the whole catalog (Badges screen, picker).
class AchievementsData {
  final List<ShowcaseBadge> earned;
  final List<ShowcaseBadge> catalog;
  const AchievementsData({this.earned = const [], this.catalog = const []});
  bool has(String id) => earned.any((b) => b.id == id);
}

final achievementsProvider =
    FutureProvider.autoDispose<AchievementsData>((ref) async {
  final dio = ref.watch(apiClientProvider).dio;
  final res = await dio.get('/me/achievements');
  final data = res.data is Map ? res.data['data'] : null;
  if (data is! Map) return const AchievementsData();
  List<ShowcaseBadge> list(Object? raw, {bool award = false}) => [
        for (final e in (raw as List? ?? const []))
          if (e is Map)
            ShowcaseBadge.fromJson(award
                ? {
                    'id': e['achievement_id'] ?? e['id'],
                    'title': e['title'] ??
                        e['achievement_title'] ??
                        e['achievement_id'],
                    'description': e['description'] ?? '',
                  }
                : Map<String, dynamic>.from(e)),
      ];
  final catalog = list(data['catalog']);
  final earnedIds = list(data['earned'], award: true).map((b) => b.id).toSet();
  return AchievementsData(
    catalog: catalog,
    earned: [
      for (final b in catalog)
        if (earnedIds.contains(b.id)) b
    ],
  );
});

/// A pixel medal (server badge icons can be emoji; the pixel UI never shows those).
const showcaseMedal = PixelArt('showcaseMedal', [
  '..yy....yy..',
  '...yy..yy...',
  '....yyyy....',
  '...ssssss...',
  '..ssuuuuss..',
  '.ssuu66uuss.',
  '.ssuu66uuss.',
  '..ssuuuuss..',
  '...ssssss...',
  '............',
]);

/// Everything under the name: bio, home town, equipped badges, stats,
/// Pasaporte, favourite spot and latest journey.
class ProfileShowcaseSection extends ConsumerWidget {
  const ProfileShowcaseSection({
    super.key,
    required this.showcase,
    required this.isMine,
    this.earnedBadges,
    this.onTapQuests,
  });
  final ProfileShowcase showcase;
  final bool isMine;
  final int? earnedBadges;
  final VoidCallback? onTapQuests;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid = PixelGrid.of(context);
    final s = showcase;
    final gap = SizedBox(height: grid.px(3));
    return Column(
        key: const ValueKey('profile_showcase'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _bioAndFavorite(context, ref, grid),
          gap,
          _badges(context, ref, grid),
          gap,
          _explorerLedger(context, grid),
          if (s.journey.isNotEmpty) ...[gap, _journey(context, grid)],
        ]);
  }

  // v0.3 (owner 2026-11-16): lettered section titles, live values beside
  // them, one panel per section with plain rows inside.
  Widget _header(BuildContext context, String title,
          {VoidCallback? onEdit, Key? editKey, String? value}) =>
      Row(children: [
        Expanded(
            child: PixelSectionTitle(title,
                value: value, valueColor: PixelPalette.greenDark)),
        if (onEdit != null)
          PixelChip('EDIT',
              key: editKey, style: PixelBoxStyle.parchment, onTap: onEdit),
      ]);

  Widget _bioAndFavorite(
      BuildContext context, WidgetRef ref, PixelGrid grid) {
    final bio = showcase.bio;
    final town = showcase.homeTown;
    final fav = showcase.favorite;
    final showFav = fav != null || isMine;
    return PixelPanel(
      key: const ValueKey('profile_bio'),
      style: PixelBoxStyle.parchment,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _header(context, 'About',
            editKey: const ValueKey('profile_edit_bio'),
            onEdit: isMine ? () => showBioEditor(context, ref, bio) : null),
        SizedBox(height: grid.px(1)),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: isMine && bio == null
              ? () => showBioEditor(context, ref, bio)
              : null,
          child: Text(
            bio ??
                (isMine
                    ? 'Tell other explorers about you: your favourite food, places, or why you travel.'
                    : 'No bio yet.'),
            style: PixelType.body(context,
                color: bio == null ? PixelPalette.slate : PixelPalette.ink),
          ),
        ),
        if (town != null) ...[
          SizedBox(height: grid.px(1)),
          Text(tr(context, en: 'From $town', tl: 'Taga-$town'),
              key: const ValueKey('profile_home_town'),
              style: PixelType.small(context, color: PixelPalette.greenDark)),
        ],
        if (showFav) ...[
          SizedBox(height: grid.px(2)),
          Container(
            height: 1.5,
            color: PixelPalette.woodLight.withValues(alpha: 0.45),
          ),
          SizedBox(height: grid.px(2)),
          Row(
            children: [
              Expanded(
                child: KeyedSubtree(
                  key: const ValueKey('profile_favorite'),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: fav == null
                        ? (isMine ? () => showFavoritePicker(context, ref) : null)
                        : () => context.push('/explore/${fav.slug}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(context,
                                  en: 'FAVORITE SPOT', tl: 'PABORITO KO')
                              .toUpperCase(),
                          style: PixelType.small(context,
                                  color: PixelPalette.goldDeep)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          fav == null
                              ? '+ Pick a favorite destination'
                              : '${fav.name} · ${fav.municipality} ›',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: PixelType.body(
                            context,
                            color: fav == null
                                ? PixelPalette.slate
                                : PixelPalette.greenDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (isMine && fav != null) ...[
                SizedBox(width: grid.px(1)),
                PixelChip(
                  'EDIT',
                  key: const ValueKey('profile_edit_favorite'),
                  style: PixelBoxStyle.parchment,
                  onTap: () => showFavoritePicker(context, ref),
                ),
              ],
            ],
          ),
        ],
      ]),
    );
  }

  Widget _badges(BuildContext context, WidgetRef ref, PixelGrid grid) {
    final b = showcase.badges;
    Widget slot(int i) {
      final badge = i < b.length ? b[i] : null;
      final canEquip = isMine && badge == null;
      return Expanded(
        child: GestureDetector(
          key: ValueKey('profile_badge_slot_$i'),
          behavior: HitTestBehavior.opaque,
          onTap: isMine
              ? () => showBadgePicker(context, ref, [for (final x in b) x.id])
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PixelItemSlot(
                icon: showcaseMedal,
                size: 60,
                filled: badge != null,
                showAddBadge: canEquip,
              ),
              SizedBox(height: grid.px(1)),
              Text(
                badge?.title ?? (isMine ? '+ Equip' : '—'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: PixelType.small(
                  context,
                  color: badge == null
                      ? PixelPalette.cream.withValues(alpha: 0.78)
                      : PixelPalette.sunLight,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return PixelPanel(
      style: PixelBoxStyle.wood,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(
            child: PixelSectionTitle(
              'Equipped badges',
              colors: PixelText3DColors.cream,
            ),
          ),
          if (earnedBadges != null) ...[
            PixelChip(
              '$earnedBadges · Case ›',
              key: const ValueKey('profile_badges'),
              style: PixelBoxStyle.gold,
              textColor: PixelPalette.ink,
              onTap: () => context.push('/profile/badges'),
            ),
            if (isMine) SizedBox(width: grid.px(1)),
          ],
          if (isMine)
            PixelChip(
              'EDIT',
              key: const ValueKey('profile_edit_badges'),
              style: PixelBoxStyle.parchment,
              onTap: () =>
                  showBadgePicker(context, ref, [for (final x in b) x.id]),
            ),
        ]),
        SizedBox(height: grid.px(2)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            color: PixelPalette.woodDeep,
            border: Border.all(color: PixelPalette.ink, width: 1.5),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            slot(0),
            SizedBox(width: grid.px(1)),
            slot(1),
            SizedBox(width: grid.px(1)),
            slot(2)
          ]),
        ),
      ]),
    );
  }

  Widget _explorerLedger(BuildContext context, PixelGrid grid) {
    final s = showcase;
    final frac = s.townsTotal == 0
        ? 0.0
        : (s.townsVisited.length / s.townsTotal).clamp(0.0, 1.0);
    Widget statTile(String value, String label, {VoidCallback? onTap}) {
      final tile = Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        decoration: BoxDecoration(
          color: PixelPalette.paper,
          border: Border.all(
            color: PixelPalette.woodLight.withValues(alpha: 0.7),
            width: 1.5,
          ),
        ),
        child: Column(children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: PixelType.numbers(context, color: PixelPalette.greenDark),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PixelType.small(context, color: PixelPalette.slate),
          ),
        ]),
      );
      return Expanded(
        child: onTap == null
            ? tile
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  pixelTick(context);
                  onTap();
                },
                child: tile,
              ),
      );
    }

    return PixelPanel(
      key: const ValueKey('profile_stats'),
      style: PixelBoxStyle.parchment,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          statTile('${s.quests}', 'Quests', onTap: onTapQuests),
          const SizedBox(width: 6),
          statTile('${s.spotsPosted}', 'Spots'),
          const SizedBox(width: 6),
          statTile('${s.trails}', 'Trails'),
          const SizedBox(width: 6),
          statTile(
              s.bestWeeklyRank == null ? '—' : '#${s.bestWeeklyRank}', 'Best'),
        ]),
        SizedBox(height: grid.px(3)),
        Container(
          height: 1.5,
          color: PixelPalette.woodLight.withValues(alpha: 0.45),
        ),
        SizedBox(height: grid.px(2)),
        KeyedSubtree(
          key: const ValueKey('profile_pasaporte'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(
                context,
                tr(context, en: 'Town stamps', tl: 'Mga tatak ng bayan'),
                value: '${s.townsVisited.length}/${s.townsTotal}',
              ),
              const SizedBox(height: 4),
              Text(
                tr(context,
                    en: 'Pangasinan towns stamped',
                    tl: 'Mga bayan sa Pangasinan na may tatak'),
                style: PixelType.small(context, color: PixelPalette.slate),
              ),
              const SizedBox(height: 6),
              Container(
                height: 12,
                decoration: BoxDecoration(
                  color: PixelPalette.paperDim,
                  border: Border.all(color: PixelPalette.ink, width: 1.5),
                ),
                child: LayoutBuilder(
                  builder: (context, box) => Stack(children: [
                    if (frac > 0)
                      Container(
                        width: (box.maxWidth * frac).clamp(4.0, box.maxWidth),
                        color: PixelPalette.greenBright,
                      ),
                    Row(
                      children: [
                        for (var i = 1; i < 8; i++) ...[
                          const Spacer(),
                          Container(
                            width: 1,
                            color: PixelPalette.ink.withValues(alpha: 0.2),
                          ),
                        ],
                        const Spacer(),
                      ],
                    ),
                  ]),
                ),
              ),
              if (s.townsVisited.isNotEmpty) ...[
                SizedBox(height: grid.px(2)),
                Wrap(spacing: grid.px(1), runSpacing: grid.px(1), children: [
                  for (final t in s.townsVisited)
                    PixelChip(t,
                        style: PixelBoxStyle.green,
                        textColor: PixelPalette.white),
                ]),
              ],
            ],
          ),
        ),
      ]),
    );
  }

  Widget _journey(BuildContext context, PixelGrid grid) {
    String when(DateTime? d) {
      if (d == null) return '';
      final days = DateTime.now().difference(d).inDays;
      return days <= 0
          ? 'today'
          : days == 1
              ? 'yesterday'
              : '$days days ago';
    }

    return PixelPanel(
      key: const ValueKey('profile_journey'),
      style: PixelBoxStyle.parchment,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _header(context, 'Latest journey'),
        for (final (i, j) in showcase.journey.indexed) ...[
          if (i > 0) Container(height: grid.unit, color: PixelPalette.paperDim),
          Padding(
            padding: EdgeInsets.symmetric(vertical: grid.px(2)),
            child: Row(children: [
              const PixelSprite(showcaseMedal, scale: 1),
              SizedBox(width: grid.px(2)),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(j.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: PixelType.body(context)),
                      Text(
                          [
                            if (j.municipality != null) j.municipality!,
                            when(j.at)
                          ].where((x) => x.isNotEmpty).join(' · '),
                          style: PixelType.small(context,
                              color: PixelPalette.slate)),
                    ]),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

void _refresh(WidgetRef ref) {
  ref.invalidate(showcaseProvider(''));
  ref.invalidate(achievementsProvider);
}

/// Edit the bio (300 characters, as the server allows).
Future<void> showBioEditor(
    BuildContext context, WidgetRef ref, String? current) async {
  final controller = TextEditingController(text: current ?? '');
  final saved = await showPixelDialog<bool>(
    context: context,
    title: 'About you',
    content: TextField(
      key: const ValueKey('bio_field'),
      controller: controller,
      maxLength: 300,
      maxLines: 4,
      decoration: const InputDecoration(
          hintText:
              'e.g. Bangus lover from Dagupan. Chasing every sunset in Bolinao.'),
    ),
    actions: [
      PixelButton(
          label: 'Cancel',
          variant: PixelButtonVariant.secondary,
          onPressed: () =>
              Navigator.of(context, rootNavigator: true).pop(false)),
      PixelButton(
          key: const ValueKey('bio_save'),
          label: 'Save',
          onPressed: () =>
              Navigator.of(context, rootNavigator: true).pop(true)),
    ],
  );
  if (saved != true) return;
  final text = controller.text.trim();
  try {
    await ref
        .read(apiClientProvider)
        .dio
        .patch('/users/me/profile', data: {'bio': text.isEmpty ? null : text});
    _refresh(ref);
  } catch (_) {
    if (context.mounted) {
      showPixelToast(context, 'Could not save your bio. Try again.');
    }
  }
}

/// Choose up to 3 earned badges to equip, in tap order.
Future<void> showBadgePicker(
    BuildContext context, WidgetRef ref, List<String> current) async {
  AchievementsData data;
  try {
    data = await ref.read(achievementsProvider.future);
  } catch (_) {
    if (context.mounted) {
      showPixelToast(context, 'Could not load your badges. Try again.');
    }
    return;
  }
  if (!context.mounted) return;
  final picked = [...current.where(data.has)];
  final result = await showPixelDialog<List<String>>(
    context: context,
    title: 'Equip badges',
    message: data.earned.isEmpty
        ? 'Earn badges by visiting places and finishing quests.'
        : 'Pick up to 3. Tap again to remove.',
    content: StatefulBuilder(
      builder: (context, setState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final b in data.earned)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: PixelButton(
                  key: ValueKey('equip_${b.id}'),
                  label: picked.contains(b.id)
                      ? '${picked.indexOf(b.id) + 1}. ${b.title}'
                      : b.title,
                  variant: picked.contains(b.id)
                      ? PixelButtonVariant.primary
                      : PixelButtonVariant.secondary,
                  expand: true,
                  onPressed: () => setState(() {
                    if (picked.contains(b.id)) {
                      picked.remove(b.id);
                    } else if (picked.length < 3) {
                      picked.add(b.id);
                    }
                  }),
                ),
              ),
          ]),
    ),
    actions: [
      PixelButton(
          label: 'Cancel',
          variant: PixelButtonVariant.secondary,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop()),
      PixelButton(
          key: const ValueKey('equip_save'),
          label: 'Save',
          onPressed: () =>
              Navigator.of(context, rootNavigator: true).pop(picked)),
    ],
  );
  if (result == null) return;
  try {
    await ref
        .read(apiClientProvider)
        .dio
        .put('/me/featured-badges', data: {'badge_ids': result});
    _refresh(ref);
  } catch (_) {
    if (context.mounted) {
      showPixelToast(context, 'Could not equip those badges. Try again.');
    }
  }
}

/// Pick the favourite destination from your saved places.
Future<void> showFavoritePicker(BuildContext context, WidgetRef ref) async {
  final saved = await ref.read(boundedSavedSpotsProvider.future);
  if (!context.mounted) return;
  // '' = no favourite.
  final picked = await showPixelDialog<String>(
    context: context,
    title: tr(context, en: 'Favorite spot', tl: 'Paborito ko'),
    message: saved.isEmpty
        ? 'Save a destination first (the heart on a spot), then pick it here.'
        : 'Your favourite destination.',
    content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in saved.take(20))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: PixelButton(
                key: ValueKey('favorite_${s.id}'),
                label: '${s.name} · ${s.municipality}',
                variant: PixelButtonVariant.secondary,
                expand: true,
                onPressed: () =>
                    Navigator.of(context, rootNavigator: true).pop(s.id),
              ),
            ),
        ]),
    actions: [
      PixelButton(
          label: 'Remove',
          variant: PixelButtonVariant.secondary,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop('')),
      PixelButton(
          label: 'Close',
          onPressed: () => Navigator.of(context, rootNavigator: true).pop()),
    ],
  );
  if (picked == null) return;
  try {
    await ref.read(apiClientProvider).dio.put('/me/favorite-spot',
        data: {'spot_id': picked.isEmpty ? null : picked});
    _refresh(ref);
  } catch (_) {
    if (context.mounted) {
      showPixelToast(context, 'Could not save your favourite. Try again.');
    }
  }
}
