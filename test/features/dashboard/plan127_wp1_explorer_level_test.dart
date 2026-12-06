import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/pixel/pixel_grid.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/auth/models/user_model.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/dashboard/providers/home_daily_provider.dart';
import 'package:juanderquest_app/features/dashboard/widgets/home_hero.dart';
import 'package:juanderquest_app/features/juanchoice/models/juanchoice_models.dart';
import 'package:juanderquest_app/features/juanchoice/providers/juanchoice_provider.dart';
import 'package:juanderquest_app/features/profile/providers/profile_stats_provider.dart';
import 'package:juanderquest_app/features/settings/home_town.dart';

class _InertAuth extends AuthNotifier {
  _InertAuth(super.apiClient, super.refreshNotifier, UserModel user) {
    state = AuthState(user: user, token: 't');
  }

  @override
  Future<void> refreshProfile() async {}
}

Widget _wrap({
  required UserModel user,
  required Widget child,
  Completer<HomeDailyState>? dailyCompleter,
  int totalPointsEarned = 999,
}) {
  final api = ApiClient();
  final refresh = AuthRefreshNotifier();
  return ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(api),
      authProvider.overrideWith((_) => _InertAuth(api, refresh, user)),
      homeTownProvider.overrideWith((_) => Completer<HomeTownInfo>().future),
      homeTownSightingProvider.overrideWith((_) async {}),
      choiceEngagementProvider.overrideWith(
        (_) => Completer<ChoiceEngagementSummary>().future,
      ),
      homeDailyProvider.overrideWith(
        (_) => (dailyCompleter ?? Completer<HomeDailyState>()).future,
      ),
      profileStatsProvider.overrideWithValue(
        ProfileStatsModel(
          completedQuestsCount: 0,
          pendingSubmissionsCount: 0,
          totalPointsEarned: totalPointsEarned,
          ecoPioneerState: BadgeState.locked,
          heritageKeeperState: BadgeState.locked,
          foodExplorerState: BadgeState.locked,
        ),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.pixel,
      home: PixelScope(
        settings: const PixelSettings(),
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
}

void main() {
  testWidgets('HomeHero renders explorer level, curve title, and tier XP',
      (tester) async {
    final user = UserModel(
      id: 'u1',
      seedId: 'juan',
      displayName: 'Juan',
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
    );

    await tester.pumpWidget(_wrap(user: user, child: HomeHero(user: user)));
    await tester.pump();

    expect(find.text('Level 3'), findsOneWidget);
    expect(find.text('Island Roamer'), findsOneWidget);
    expect(
      find.textContaining('50 / 300 XP to level 4 · 350 total XP'),
      findsOneWidget,
    );
  });

  testWidgets('Bought cosmetic title overrides explorer curve title',
      (tester) async {
    final user = UserModel(
      id: 'u1',
      seedId: 'juan',
      displayName: 'Juan',
      email: 'juan@example.com',
      avatarUrl: '',
      role: 'user',
      demoPoints: 10,
      cosmetics: const {
        'title': {
          'asset': {'text': 'Golden Scout'},
        },
      },
      explorer: const ExplorerLevel(
        level: 3,
        title: 'Island Roamer',
        xp: 350,
        nextLevelXp: 600,
        currentTierBaseXp: 300,
      ),
    );

    await tester.pumpWidget(_wrap(user: user, child: HomeHero(user: user)));
    await tester.pump();

    expect(find.text('Golden Scout'), findsOneWidget);
    expect(find.text('Island Roamer'), findsNothing);
    expect(find.text('Level 3'), findsOneWidget);
  });

  testWidgets('HomeHero hides level chip and XP bar when explorer is null',
      (tester) async {
    final user = UserModel(
      id: 'u1',
      seedId: 'juan',
      displayName: 'Juan',
      email: 'juan@example.com',
      avatarUrl: '',
      role: 'user',
      demoPoints: 500,
      explorer: null,
    );

    await tester.pumpWidget(_wrap(user: user, child: HomeHero(user: user)));
    await tester.pump();

    expect(find.byKey(const ValueKey('home_hero_level_chip')), findsNothing);
    expect(find.byKey(const ValueKey('home_hero_level')), findsNothing);
  });

  testWidgets('HomePurseStrip shows placeholder – while daily data loads',
      (tester) async {
    final user = UserModel(
      id: 'u1',
      seedId: 'juan',
      displayName: 'Juan',
      email: 'juan@example.com',
      avatarUrl: '',
      role: 'user',
      demoPoints: 10,
    );

    await tester.pumpWidget(
      _wrap(
        user: user,
        child: const HomePurseStrip(),
        totalPointsEarned: 999,
      ),
    );
    await tester.pump();

    expect(find.text('–'), findsOneWidget);
    expect(find.text('999'), findsNothing);
  });
}
