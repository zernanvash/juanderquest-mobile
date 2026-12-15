import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/pixel/pixel_box.dart';
import 'package:juanderquest_app/core/pixel/pixel_grid.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/app_update/domain/update_classification.dart';
import 'package:juanderquest_app/features/app_update/domain/update_repository.dart';
import 'package:juanderquest_app/features/app_update/models/app_version_info.dart';
import 'package:juanderquest_app/features/app_update/providers/app_update_provider.dart'
    hide apiClientProvider;
import 'package:juanderquest_app/features/app_update/providers/startup_update_controller.dart';
import 'package:juanderquest_app/features/auth/models/user_model.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/dashboard/providers/home_daily_provider.dart';
import 'package:juanderquest_app/features/dashboard/widgets/home_daily_tasks_panel.dart';
import 'package:juanderquest_app/features/dashboard/widgets/home_hero.dart';
import 'package:juanderquest_app/features/dashboard/widgets/home_promo_panel.dart';
import 'package:juanderquest_app/features/dashboard/widgets/home_vlog_panel.dart';
import 'package:juanderquest_app/features/juanchoice/models/juanchoice_models.dart';
import 'package:juanderquest_app/features/juanchoice/providers/juanchoice_provider.dart';
import 'package:juanderquest_app/features/navigation/models/route_model.dart';
import 'package:juanderquest_app/features/navigation/providers/active_trail_session_provider.dart';
import 'package:juanderquest_app/features/profile/providers/profile_stats_provider.dart';
import 'package:juanderquest_app/features/settings/home_town.dart';
import 'package:juanderquest_app/features/shop/models/cosmetic_item.dart';
import 'package:juanderquest_app/features/shop/models/voucher_model.dart';
import 'package:juanderquest_app/features/shop/providers/cosmetics_provider.dart';
import 'package:juanderquest_app/features/shop/providers/shop_nav_provider.dart';
import 'package:juanderquest_app/features/shop/providers/voucher_provider.dart';
import 'package:juanderquest_app/features/shop/screens/shop_screen.dart';

class _StubAuth extends AuthNotifier {
  _StubAuth(super.apiClient, super.refreshNotifier, UserModel user) {
    state = AuthState(user: user, token: 'tok');
  }
  @override
  Future<void> refreshProfile() async {}
}

class _StubCosmetics extends CosmeticsNotifier {
  _StubCosmetics(super.ref, CosmeticsState initial) {
    state = initial;
  }
  @override
  Future<void> load() async {}
}

class _StubVouchers extends VoucherNotifier {
  _StubVouchers(super.ref, VoucherState initial) {
    state = initial;
  }
  @override
  Future<void> fetchVouchers() async {}
}

class _StubUpdateRepo implements IUpdateRepository {
  _StubUpdateRepo(this.release);
  final AppVersionInfo? release;
  @override
  Future<AppVersionInfo?> fetchBackendVersionMetadata({
    Duration timeout = const Duration(seconds: 3),
  }) async =>
      release;
  @override
  Future<bool> isDartPatchAvailable() async => false;
  @override
  Future<bool> downloadAndInstallDartPatch({
    void Function(double progress)? onProgress,
  }) async =>
      false;
  @override
  Future<bool> syncContentBundle(
    ContentManifestMetadata metadata, {
    void Function(double progress)? onProgress,
  }) async =>
      false;
  @override
  Future<void> restartApp() async {}
}

class _StubStartup extends StartupUpdateController {
  _StubStartup(super.repository, StartupGateState initial) {
    state = initial;
  }
  @override
  Future<void> initStartupGate() async {}
}

ApiClient _stubApi() {
  final api = ApiClient(enableRetries: false);
  api.dio.interceptors.insert(
    0,
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {'success': true, 'data': <String, dynamic>{}},
        ),
      ),
    ),
  );
  return api;
}

UserModel _user({
  String name = 'Ana Santos',
  bool hasWallet = false,
  Map<String, dynamic>? cosmetics,
}) =>
    UserModel(
      id: 'u-wp2',
      seedId: 'u-wp2',
      displayName: name,
      email: 'ana@example.test',
      avatarUrl: '',
      role: 'explorer',
      demoPoints: 400,
      walletAddress:
          hasWallet ? '0x1111111111111111111111111111111111111111' : null,
      explorer: const ExplorerLevel(
        level: 4,
        title: 'Trail Scout',
        xp: 420,
        nextLevelXp: 600,
        currentTierBaseXp: 300,
      ),
      cosmetics: cosmetics,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'tutorial_seen_shop': 'true',
      'tutorial_seen_home': 'true',
    });
  });

  group('Plan 137 WP2 — Home hero, promo, daily tasks, vlog', () {
    testWidgets(
        'HomeHero compacts sparse stats and switches to 2x2 grid at narrow width / 2.0x text',
        (tester) async {
      final api = _stubApi();
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(
              (ref) => _StubAuth(
                api,
                ref.watch(authRefreshProvider.notifier),
                _user(name: 'Maria Clara De Los Santos-Villanueva'),
              ),
            ),
            homeTownProvider.overrideWith(
              (_) async => const HomeTownInfo(
                  town: null, source: 'none', options: []),
            ),
            homeTownSightingProvider.overrideWith((_) async {}),
            choiceEngagementProvider.overrideWith(
              (_) async => const ChoiceEngagementSummary(
                currentStreak: 0,
                longestStreak: 0,
                nextMilestone: null,
                verifiedVisits: 0,
                uniqueDestinations: 0,
                municipalities: 0,
                participations: 0,
                challenges: [],
              ),
            ),
            homeDailyProvider.overrideWith(
              (_) async => const HomeDailyState(
                stamps: 0,
                missions: [],
                streak: 0,
              ),
            ),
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
          child: PixelScope(
            settings: const PixelSettings(reduceMotion: true),
            child: MaterialApp(
              theme: AppTheme.pixel,
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 568),
                  textScaler: TextScaler.linear(2.0),
                  disableAnimations: true,
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(8),
                    child: HomeHero(
                      user: _user(name: 'Maria Clara De Los Santos-Villanueva'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('home_hero_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_hero_level_chip')), findsOneWidget);

      // In 2x2 mode, TOWNS sits strictly below QUESTS.
      final questsRect = tester.getRect(find.text('QUESTS: 0'));
      final townsRect = tester.getRect(find.text('TOWNS: 0'));
      expect(townsRect.top, greaterThan(questsRect.top));
    });

    testWidgets(
        'HomePromoPanel suppresses redundant Feedback eyebrow when title names it and stays quiet/flat',
        (tester) async {
      final versionWithFeedbackTitle = AppVersionInfo(
        versionCode: 249,
        versionName: '0.4.22',
        downloadUrl: 'https://example.test/a.apk',
        changelog: 'x',
        promoPanel: const HomePromoPanelConfig(
          campaignId: 'c-fb',
          title: 'Share Your Beta Feedback!',
          body: 'Ibahagi ang iyong karanasan sa aming maikling survey para mapaganda pa ang app.',
          ctaLabel: 'Buksan ang Survey',
          url: 'https://forms.gle/test',
        ),
      );
      final repo = _StubUpdateRepo(versionWithFeedbackTitle);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            updateRepositoryProvider.overrideWithValue(repo),
            startupUpdateControllerProvider.overrideWith(
              (_) => _StubStartup(
                repo,
                StartupGateState(
                    phase: GatePhase.ready,
                    latestVersion: versionWithFeedbackTitle),
              ),
            ),
          ],
          child: PixelScope(
            settings: const PixelSettings(reduceMotion: true),
            child: MaterialApp(
              theme: AppTheme.pixel,
              home: const Scaffold(
                  body: SingleChildScrollView(child: HomePromoPanel())),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('home_promo_panel')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_promo_eyebrow')), findsNothing);
      final panel = tester.widget<PixelPanel>(
        find.byKey(const ValueKey('home_promo_panel')),
      );
      expect(panel.style.bevel, isFalse);
      expect(panel.style.shadowPx, 0);
      expect(panel.textured, isFalse);
    });

    testWidgets(
        'HomeDailyTasksPanel and HomeVlogPanel use quiet panels and keep active trail actions',
        (tester) async {
      const trail = ActiveTrailSessionState(
        isRunning: true,
        trailId: 't-1',
        trailTitle: 'Bolinao Coastal Trail',
        totalStops: 3,
        totalKm: 5.4,
        nextStopName: 'Cape Bolinao Lighthouse',
        nextStopPosition: 1,
        distanceToNextStopM: 120,
        isWithinStopTolerance: true,
        destination: NavTarget(
          name: 'Cape Bolinao Lighthouse',
          lat: 16.308,
          lng: 119.786,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeSavedVlogsProvider.overrideWith((_) async => const []),
            activeTrailSessionProvider.overrideWith(
              (ref) => _StaticTrailNotifier(ref, trail),
            ),
          ],
          child: PixelScope(
            settings: const PixelSettings(reduceMotion: true),
            child: MaterialApp(
              theme: AppTheme.pixel,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      HomeDailyTasksPanel(
                        missions: const [],
                        onOpen: (_) {},
                      ),
                      const HomeVlogPanel(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final dailyPanel = tester.widget<PixelPanel>(
        find.byKey(const ValueKey('home_daily_tasks')),
      );
      expect(dailyPanel.style.bevel, isFalse);
      expect(dailyPanel.style.shadowPx, 0);

      final vlogPanel = tester.widget<PixelPanel>(
        find.byKey(const ValueKey('home_vlog_panel')),
      );
      expect(vlogPanel.style.bevel, isFalse);
      expect(vlogPanel.style.shadowPx, 0);
      expect(find.byKey(const ValueKey('home_vlog_resume_trail')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('home_vlog_record_clip')),
          findsOneWidget);
    });
  });

  group('Plan 137 WP2 — Shop Hub & My Inventory', () {
    testWidgets(
        'Shop hub uses plain Bazaar stalls heading; Inventory puts header above wallet prompt, uses flat segmented tabs, and Browse cosmetics sets category 0 without purchase',
        (tester) async {
      final api = _stubApi();
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(
              (ref) => _StubAuth(
                api,
                ref.watch(authRefreshProvider.notifier),
                _user(hasWallet: false),
              ),
            ),
            cosmeticsProvider.overrideWith(
              (ref) => _StubCosmetics(ref, const CosmeticsState()),
            ),
            voucherProvider.overrideWith(
              (ref) => _StubVouchers(ref, VoucherState()),
            ),
          ],
          child: PixelScope(
            settings: const PixelSettings(reduceMotion: true),
            child: MaterialApp(
              theme: AppTheme.pixel,
              home: const ShopScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Bazaar stalls heading is plain (no PixelPanel inside shop_bazaar_awning).
      expect(find.byKey(const ValueKey('shop_bazaar_awning')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('shop_bazaar_awning')),
          matching: find.byType(PixelPanel),
        ),
        findsNothing,
      );

      // Navigate into My Inventory (1 tap from hub).
      await tester.tap(find.byKey(const ValueKey('shop_tab_3')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Header ("My Inventory" + "< All") sits ABOVE the purchase-only wallet prompt.
      final backRect = tester.getRect(find.byKey(const ValueKey('shop_back_to_hub')));
      final walletRect = tester.getRect(find.byKey(const ValueKey('shop_link_wallet')));
      expect(backRect.top, lessThan(walletRect.top));
      expect(find.textContaining('only needed to buy cosmetics'), findsOneWidget);

      // Flat segmented control exposes selected semantics on My Look / My Vouchers.
      final sem = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.bySemanticsLabel('My Look')),
        matchesSemantics(
          label: 'My Look',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('My Vouchers')),
        matchesSemantics(
          label: 'My Vouchers',
          isButton: true,
          hasSelectedState: true,
          isSelected: false,
        ),
      );

      // Empty My Look has Browse cosmetics action -> sets shopCategoryProvider = 0.
      expect(find.byKey(const ValueKey('shop_owned_empty')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('shop_browse_cosmetics')));
      await tester.pump();

      final container =
          ProviderScope.containerOf(tester.element(find.byType(ShopScreen)));
      expect(container.read(shopCategoryProvider), 0);

      // Back returns to hub (null).
      await tester.tap(find.byKey(const ValueKey('shop_back_to_hub')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(container.read(shopCategoryProvider), isNull);
      sem.dispose();
    });

    testWidgets(
        'Populated My Inventory keeps Equip and Show QR controls visible at 320x568 with 2.0x text',
        (tester) async {
      final api = _stubApi();
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const titleItem = CosmeticItem(
        id: 't-1',
        kind: 'title',
        name: 'Pangasinan Pioneer',
        rarity: 'rare',
        asset: {'text': 'Pangasinan Pioneer'},
        owned: true,
        equipped: false,
        buyable: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(
              (ref) => _StubAuth(
                api,
                ref.watch(authRefreshProvider.notifier),
                _user(hasWallet: true),
              ),
            ),
            cosmeticsProvider.overrideWith(
              (ref) => _StubCosmetics(
                ref,
                const CosmeticsState(
                  items: [titleItem],
                  owned: [OwnedCosmetic(item: titleItem, source: 'purchase')],
                ),
              ),
            ),
            voucherProvider.overrideWith(
              (ref) => _StubVouchers(
                ref,
                VoucherState(
                  redeemedVouchers: [
                    RedeemedVoucherModel(
                      voucherId: 'v-1',
                      merchantName: 'Aling Nena',
                      offerTitle: 'Free Halo-Halo',
                      code: 'JDQ-HALO-1',
                      redeemedAt: DateTime.utc(2026, 12, 14),
                      costPoints: 50,
                    ),
                    RedeemedVoucherModel(
                      voucherId: 'v-2',
                      merchantName: 'Old Cafe',
                      offerTitle: 'Expired Discount',
                      code: 'JDQ-OLD-2',
                      redeemedAt: DateTime.utc(2026, 11, 1),
                      usedAt: DateTime.utc(2026, 11, 2),
                      costPoints: 30,
                    ),
                  ],
                ),
              ),
            ),
            shopCategoryProvider.overrideWith((_) => 3),
          ],
          child: PixelScope(
            settings: const PixelSettings(reduceMotion: true),
            child: MaterialApp(
              theme: AppTheme.pixel,
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 568),
                  textScaler: TextScaler.linear(2.0),
                  disableAnimations: true,
                ),
                child: const ShopScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('shop_owned_equip_t-1')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('shop_inv_vouchers')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('shop_show_qr_JDQ-HALO-1')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('shop_show_qr_JDQ-OLD-2')),
          findsOneWidget);
    });
  });
}

class _StaticTrailNotifier extends ActiveTrailSessionNotifier {
  _StaticTrailNotifier(super.ref, ActiveTrailSessionState initial) {
    state = initial;
  }
}
