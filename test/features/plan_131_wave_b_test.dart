import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/pixel/pixel_controls.dart';
import 'package:juanderquest_app/core/pixel/pixel_grid.dart';
import 'package:juanderquest_app/core/pixel/pixel_item_slot.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/auth/models/user_model.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/cosmetics/screens/appearance_screen.dart';
import 'package:juanderquest_app/features/cosmetics/widgets/cosmetic_avatar.dart';
import 'package:juanderquest_app/features/dashboard/providers/home_daily_provider.dart';
import 'package:juanderquest_app/features/dashboard/widgets/home_command_grid.dart';
import 'package:juanderquest_app/features/dashboard/widgets/home_hero.dart';
import 'package:juanderquest_app/features/juanchoice/models/juanchoice_models.dart';
import 'package:juanderquest_app/features/juanchoice/providers/juanchoice_provider.dart';
import 'package:juanderquest_app/features/profile/providers/profile_hub_provider.dart';
import 'package:juanderquest_app/features/profile/providers/profile_stats_provider.dart';
import 'package:juanderquest_app/features/profile/showcase.dart';
import 'package:juanderquest_app/features/settings/home_town.dart';
import 'package:juanderquest_app/features/settings/screens/settings_screen.dart';
import 'package:juanderquest_app/features/shop/models/cosmetic_item.dart';
import 'package:juanderquest_app/features/shop/providers/cosmetics_provider.dart';

class _Auth extends AuthNotifier {
  _Auth(super.apiClient, super.refreshNotifier, UserModel user) {
    state = AuthState(user: user, token: 't');
  }

  @override
  Future<void> refreshProfile() async {}
}

/// Equipping updates the loadout, like the real notifier after the server
/// answers, so the hero preview can be checked.
class _Cosmetics extends CosmeticsNotifier {
  _Cosmetics(super.ref, CosmeticsState initial) {
    state = initial;
  }

  final equipped = <String>[];

  @override
  Future<void> load() async {}

  @override
  Future<String?> equip(CosmeticItem item, {bool clear = false}) async {
    equipped.add(clear ? 'clear:${item.id}' : item.id);
    final key = '${item.kind}_id';
    state = CosmeticsState(
      items: state.items,
      owned: state.owned,
      loadout: {...state.loadout, key: clear ? null : item.id},
    );
    return null;
  }
}

const _gold = CosmeticItem(
  id: 'color-gold',
  kind: 'name_color',
  name: 'Gold Ink',
  rarity: 'rare',
  asset: {'color': '#f6a85a'},
  owned: true,
  equipped: false,
  buyable: false,
);

const _ribbon = CosmeticItem(
  id: 'title-roamer',
  kind: 'title',
  name: 'Roamer Ribbon',
  rarity: 'common',
  asset: {'text': 'Island Roamer'},
  owned: true,
  equipped: false,
  buyable: false,
);

const _ring = CosmeticItem(
  id: 'frame-ring',
  kind: 'frame',
  name: 'Sun Ring',
  rarity: 'rare',
  asset: {
    'colors': ['#ffd166', '#f6a85a'],
    'width': 4,
  },
  owned: true,
  equipped: false,
  buyable: false,
);

const _owned = CosmeticsState(
  items: [_gold, _ribbon, _ring],
  owned: [
    OwnedCosmetic(item: _gold, source: 'purchase'),
    OwnedCosmetic(item: _ribbon, source: 'purchase'),
    OwnedCosmetic(item: _ring, source: 'purchase'),
  ],
);

final _user = UserModel(
  id: 'u1',
  seedId: 'juan',
  displayName: 'Juan Tester',
  email: 'juan@example.com',
  avatarUrl: '',
  role: 'user',
  demoPoints: 10,
  explorer: const ExplorerLevel(
    level: 3,
    title: 'Island Roamer',
    xp: 350,
    nextLevelXp: 600,
    currentTierBaseXp: 300,
  ),
  cosmetics: const {
    'frame': {
      'asset': {
        'colors': ['#ffd166', '#f6a85a'],
        'width': 4,
      },
    },
  },
);

late _Cosmetics _fixture;

Widget _app(Widget child, {CosmeticsState cosmetics = _owned}) {
  final api = ApiClient();
  final refresh = AuthRefreshNotifier();
  return ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(api),
      authProvider.overrideWith((_) => _Auth(api, refresh, _user)),
      cosmeticsProvider
          .overrideWith((ref) => _fixture = _Cosmetics(ref, cosmetics)),
      homeTownProvider.overrideWith((_) async => const HomeTownInfo(
          town: 'Dagupan', source: 'manual', options: [])),
      homeTownSightingProvider.overrideWith((_) async {}),
      showcaseProvider('').overrideWith((_) async => const ProfileShowcase(
            bio: 'Bangus lover',
            badges: [ShowcaseBadge(id: 'b1', title: 'First Steps')],
          )),
      profileProgressProvider('').overrideWith((_) async =>
          const ProfileProgressState(progressPublic: false, items: [])),
      choiceEngagementProvider.overrideWith(
        (_) => Completer<ChoiceEngagementSummary>().future,
      ),
      homeDailyProvider.overrideWith((_) => Completer<HomeDailyState>().future),
      profileStatsProvider.overrideWithValue(
        ProfileStatsModel(
          completedQuestsCount: 0,
          pendingSubmissionsCount: 0,
          totalPointsEarned: 0,
          ecoPioneerState: BadgeState.locked,
          heritageKeeperState: BadgeState.locked,
          foodExplorerState: BadgeState.locked,
        ),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.pixel,
      home: PixelScope(settings: const PixelSettings(), child: child),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _size(WidgetTester tester, Size size, {double text = 1.0}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

void main() {
  group('B.1 Dressing Room', () {
    testWidgets('LOOK swatch picker equips and the hero preview updates',
        (tester) async {
      _size(tester, const Size(400, 900));
      await tester.pumpWidget(_app(const AppearanceScreen()));
      await _settle(tester);

      expect(
          find.byKey(const ValueKey('appearance_hero_avatar')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('appearance_look_panel')), findsOneWidget);
      // Every slot shows a swatch, even before anything is equipped.
      expect(find.text('Default'), findsNWidgets(4));

      await tester
          .tap(find.byKey(const ValueKey('appearance_name_color_choose')));
      await _settle(tester);
      expect(find.text('Choose Name colour'), findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('appearance_pick_color-gold')));
      await _settle(tester);

      expect(_fixture.equipped, ['color-gold']);
      final name = tester
          .widget<Text>(find.byKey(const ValueKey('appearance_hero_name')));
      expect(name.style?.color, const Color(0xFFF6A85A));
      expect(find.text('Gold Ink'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('appearance_title_choose')));
      await _settle(tester);
      await tester
          .tap(find.byKey(const ValueKey('appearance_pick_title-roamer')));
      await _settle(tester);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('appearance_hero_title')),
          matching: find.text('Island Roamer'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('INFO has a real switch; BADGES has three item slots',
        (tester) async {
      _size(tester, const Size(400, 900));
      await tester.pumpWidget(_app(const AppearanceScreen(initialTab: 0)));
      await _settle(tester);
      expect(find.byKey(const ValueKey('appearance_photo_change')),
          findsOneWidget);
      expect(find.text('Bangus lover'), findsOneWidget);
      expect(find.byKey(const ValueKey('appearance_progress_public')),
          findsOneWidget);
      expect(
          tester
              .widget<PixelSwitch>(
                  find.byKey(const ValueKey('appearance_progress_public')))
              .value,
          isFalse);

      await tester.tap(find.text('BADGES'));
      await _settle(tester);
      expect(find.byType(PixelItemSlot), findsNWidgets(3));
      expect(find.text('First Steps'), findsOneWidget);
      expect(
          find.byKey(const ValueKey('appearance_badge_case')), findsOneWidget);
    });

    for (final size in const [Size(320, 568), Size(568, 320)]) {
      testWidgets('no overflow on every tab at $size, 2.0x text',
          (tester) async {
        _size(tester, size, text: 2.0);
        for (final tab in [0, 1, 2]) {
          await tester.pumpWidget(_app(AppearanceScreen(initialTab: tab)));
          await _settle(tester);
          expect(tester.takeException(), isNull, reason: 'tab $tab');
        }
      });
    }
  });

  group('B.2 Settings', () {
    testWidgets('three groups; on/off rows are PixelSwitches with no chevron',
        (tester) async {
      _size(tester, const Size(400, 1600));
      await tester.pumpWidget(_app(const SettingsScreen()));
      await _settle(tester);

      for (final group in const ['ACCOUNT', 'PREFERENCES', 'SYSTEM & ABOUT']) {
        expect(find.text(group), findsOneWidget, reason: group);
      }
      for (final gone in const ['ACTIVITY', 'Appearance', 'Home town']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      expect(find.text('Island Roamer'), findsOneWidget);
      expect(find.text('Edit ›'), findsOneWidget);

      for (final key in const [
        'settings_music',
        'settings_sounds',
        'settings_reduce_motion',
      ]) {
        final row = find.byKey(ValueKey(key));
        expect(find.descendant(of: row, matching: find.byType(PixelSwitch)),
            findsOneWidget,
            reason: key);
        expect(find.descendant(of: row, matching: find.text('>')), findsNothing,
            reason: key);
        expect(
            find.descendant(of: row, matching: find.text('On')), findsNothing);
      }

      final music = find.descendant(
        of: find.byKey(const ValueKey('settings_reduce_motion')),
        matching: find.byType(PixelSwitch),
      );
      final before = tester.widget<PixelSwitch>(music).value;
      await tester.tap(find.byKey(const ValueKey('settings_reduce_motion')));
      await _settle(tester);
      expect(tester.widget<PixelSwitch>(music).value, !before);
    });

    for (final size in const [Size(320, 568), Size(568, 320)]) {
      testWidgets('no overflow at $size, 2.0x text', (tester) async {
        _size(tester, size, text: 2.0);
        await tester.pumpWidget(_app(const SettingsScreen()));
        await _settle(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('B.3 Home', () {
    testWidgets('HomeHero draws a circular framed CosmeticAvatar',
        (tester) async {
      _size(tester, const Size(400, 900));
      await tester.pumpWidget(_app(
          Scaffold(body: SingleChildScrollView(child: HomeHero(user: _user)))));
      await _settle(tester);
      final avatar = tester.widget<CosmeticAvatar>(
          find.byKey(const ValueKey('home_hero_profile')));
      expect(avatar.size, 44);
      expect(avatar.frame?['width'], 4);
      // One card-level tap target, not five.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home_hero_card')),
          matching: find.byType(GestureDetector),
        ),
        findsNothing,
      );
    });

    for (final width in const [400.0, 260.0]) {
      testWidgets('command grid has no lonely tile at $width dp',
          (tester) async {
        _size(tester, Size(width + 24, 1200));
        await tester.pumpWidget(_app(Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: HomeCommandGrid(onNavigate: (_) {}),
          ),
        )));
        await _settle(tester);
        final grid = tester.getRect(find.byType(HomeCommandGrid));
        // Every tile in the last grid row fills the row with the others;
        // the arcade tile is full width.
        final arcade =
            tester.getRect(find.byKey(const ValueKey('home_tile_arcade')));
        expect(arcade.width, closeTo(grid.width, 1));
        final tiles = [
          for (final k in const [
            'home_menu_quests',
            'home_tile_merchants',
            'home_tile_vote',
            'home_tile_plaza',
            'home_tile_quizzes',
            'home_tile_add_spot',
            'home_tile_map',
            'home_tile_almanac',
            'home_tile_suki',
          ])
            tester.getRect(find.byKey(ValueKey(k))),
        ];
        final lastTop = tiles.map((r) => r.top).reduce((a, b) => a > b ? a : b);
        final lastRow = tiles.where((r) => (r.top - lastTop).abs() < 1);
        final rowWidth = lastRow.fold<double>(0, (w, r) => w + r.width) +
            5.0 * (lastRow.length - 1);
        expect(rowWidth, closeTo(grid.width, 1));
      });
    }

    for (final size in const [Size(320, 568), Size(568, 320)]) {
      testWidgets('hero, purse and grid have no overflow at $size, 2.0x text',
          (tester) async {
        _size(tester, size, text: 2.0);
        await tester.pumpWidget(_app(Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const HomePurseStrip(),
                HomeHero(user: _user),
                HomeCommandGrid(onNavigate: (_) {}),
              ],
            ),
          ),
        )));
        await _settle(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
