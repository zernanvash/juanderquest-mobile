import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/pixel/generated/pixel_palette.g.dart';
import 'package:juanderquest_app/core/pixel/pixel_box.dart';
import 'package:juanderquest_app/core/pixel/pixel_controls.dart';
import 'package:juanderquest_app/core/pixel/pixel_grid.dart';
import 'package:juanderquest_app/core/pixel/pixel_input.dart';
import 'package:juanderquest_app/core/pixel/pixel_text.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/app_update/domain/update_classification.dart';
import 'package:juanderquest_app/features/app_update/domain/update_repository.dart';
import 'package:juanderquest_app/features/app_update/models/app_version_info.dart';
import 'package:juanderquest_app/features/app_update/providers/app_update_provider.dart'
    hide apiClientProvider;
import 'package:juanderquest_app/features/app_update/providers/startup_update_controller.dart';
import 'package:juanderquest_app/features/auth/models/user_model.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/cultural_quizzes/providers/cultural_quiz_provider.dart';
import 'package:juanderquest_app/features/dashboard/home_tips.dart';
import 'package:juanderquest_app/features/dashboard/providers/home_daily_provider.dart';
import 'package:juanderquest_app/features/dashboard/providers/home_qotd_provider.dart';
import 'package:juanderquest_app/features/dashboard/screens/dashboard_screen.dart';
import 'package:juanderquest_app/features/juanchoice/models/juanchoice_models.dart';
import 'package:juanderquest_app/features/juanchoice/providers/juanchoice_provider.dart';
import 'package:juanderquest_app/features/quests/providers/campaign_provider.dart';
import 'package:juanderquest_app/features/quests/providers/quest_provider.dart';
import 'package:juanderquest_app/features/shop/models/cosmetic_item.dart';
import 'package:juanderquest_app/features/shop/models/voucher_model.dart';
import 'package:juanderquest_app/features/shop/providers/cosmetics_provider.dart';
import 'package:juanderquest_app/features/shop/providers/shop_nav_provider.dart';
import 'package:juanderquest_app/features/shop/providers/voucher_provider.dart';
import 'package:juanderquest_app/features/shop/screens/shop_screen.dart';
import 'package:juanderquest_app/features/spots/providers/hidden_gem_provider.dart';
import 'package:juanderquest_app/features/spots/providers/spot_discovery_provider.dart';
import 'package:juanderquest_app/features/submissions/providers/submission_provider.dart';

/// Plan 137 WP0: reproducible comparison fixtures for the style sheet,
/// Home (promo + sparse stats), Shop hub, and My Inventory (both tabs).
///
/// Baseline metadata:
/// - Mobile base SHA: 62b0be7 (v0.4.22)
/// - Logical viewport: 360 x 800, devicePixelRatio: 2.0 (720 x 1600 px)
/// - Font: Silkscreen (default), artPx: auto (1.5 at <400 dp, 2.0 at >=400 dp)
/// - Language: EN (default), Appearance: light, effectiveTextScaler: 1.0
///
/// Set `PLAN_137_CAPTURE_DIR` to write deterministic PNG snapshots for visual
/// before/after review.

const _captureRootKey = ValueKey('plan137_capture_root');

Future<void> _capturePng(WidgetTester tester, String fileName) async {
  final dir = Platform.environment['PLAN_137_CAPTURE_DIR'];
  if (dir == null || dir.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureRootKey),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes != null) {
      final outDir = Directory(dir);
      if (!outDir.existsSync()) outDir.createSync(recursive: true);
      File('${outDir.path}/$fileName')
          .writeAsBytesSync(bytes.buffer.asUint8List());
    }
  });
}

class _MemoryTipsStore implements HomeTipsStore {
  @override
  Future<bool> seen() async => true;
  @override
  Future<void> markSeen() async {}
  @override
  Future<void> reset() async {}
}

class _StubAuth extends AuthNotifier {
  _StubAuth(super.apiClient, super.refreshNotifier, UserModel? user) {
    state = AuthState(user: user, token: user == null ? null : 'fixture-tok');
  }
  @override
  Future<void> refreshProfile() async {}
}

class _StubQuests extends QuestNotifier {
  _StubQuests(super.apiClient) {
    state = QuestState(quests: const [], isLoading: false);
  }
  @override
  Future<void> fetchQuests({String? category}) async {}
}

class _StubCampaigns extends CampaignNotifier {
  _StubCampaigns(super.apiClient) {
    state = const CampaignState(campaigns: [], hasLoaded: true);
  }
  @override
  Future<void> fetchCampaigns({
    String? municipality,
    bool forceRefresh = false,
  }) async {}
}

class _StubSubmissions extends SubmissionNotifier {
  _StubSubmissions(super.apiClient) {
    state = SubmissionState(submissions: const [], isLoading: false);
  }
  @override
  Future<void> fetchSubmissions({bool force = false}) async {}
}

class _StubSpots extends SpotDiscoveryNotifier {
  _StubSpots(super.ref) {
    state = const SpotDiscoveryState(isInitialLoading: false);
  }
  @override
  Future<void> initialize() async {}
  @override
  Future<void> load({
    String query = '',
    String category = '',
    String intent = '',
    bool refresh = false,
  }) async {}
}

class _StubQotd extends HomeQotdNotifier {
  _StubQotd(super.ref) : super(autoLoad: false) {
    state = const AsyncValue.data(
      HomeQotdState(
        date: '2026-12-15',
        questionId: 'q-137',
        questionText: 'Which town is known for Hundred Islands?',
        quizTitle: 'Pangasinan Lore',
        options: [HomeQotdOption(id: 'o1', ordinal: 1, text: 'Alaminos')],
      ),
    );
  }
}

class _StubUpdateRepo implements IUpdateRepository {
  _StubUpdateRepo([this.release]);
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

class _StubQuizRadar extends QuizRadarNotifier {
  _StubQuizRadar(super.ref);
  @override
  Future<void> refreshFromHome({bool force = false}) async {}
}

ApiClient _stubApi() {
  final api = ApiClient(enableRetries: false);
  api.dio.interceptors.insert(
    0,
    InterceptorsWrapper(
      onRequest: (options, handler) {
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {'success': true, 'data': <String, dynamic>{}},
          ),
        );
      },
    ),
  );
  return api;
}

UserModel _fictionalUser({bool hasWallet = false}) => UserModel(
      id: 'u-fixture-137',
      seedId: 'ana-santos',
      displayName: 'Ana Santos',
      email: 'ana.fixture@example.test',
      avatarUrl: '',
      role: 'explorer',
      demoPoints: 340,
      scoutReputation: 45,
      walletAddress:
          hasWallet ? '0x1111111111111111111111111111111111111111' : null,
      explorer: const ExplorerLevel(
        level: 2,
        title: 'Wayfarer',
        xp: 140,
        nextLevelXp: 300,
        currentTierBaseXp: 100,
      ),
    );

class _StyleFixtureWidget extends StatefulWidget {
  const _StyleFixtureWidget({
    required this.onCardTap,
    required this.onSecondaryTap,
    required this.onPrimaryTap,
    required this.onGhostTap,
    required this.onChipTap,
  });

  final VoidCallback onCardTap;
  final VoidCallback onSecondaryTap;
  final VoidCallback onPrimaryTap;
  final VoidCallback onGhostTap;
  final VoidCallback onChipTap;

  @override
  State<_StyleFixtureWidget> createState() => _StyleFixtureWidgetState();
}

class _StyleFixtureWidgetState extends State<_StyleFixtureWidget> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    return Scaffold(
      backgroundColor: PixelPalette.paper,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(grid.gutter),
          children: [
            Text('Plan 137 Style Fixture', style: PixelType.title(context)),
            SizedBox(height: grid.px(3)),
            GestureDetector(
              key: const ValueKey('fixture_enclosing_card'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onCardTap,
              child: PixelPanel(
                key: const ValueKey('fixture_static_panel'),
                style: PixelBoxStyle.quiet,
                textured: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Static information card',
                        style: PixelType.title(context)),
                    SizedBox(height: grid.px(1)),
                    Text(
                      'A longer descriptive paragraph that explains the card '
                      'context without competing with the main action button.',
                      style: PixelType.body(context, color: PixelPalette.slate),
                    ),
                    SizedBox(height: grid.px(2)),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const PixelChip(
                          'Passive status tag',
                          key: ValueKey('fixture_passive_chip'),
                          boxed: false,
                          textColor: PixelPalette.slate,
                        ),
                        PixelChip(
                          'Tappable Filter',
                          key: const ValueKey('fixture_tappable_chip'),
                          style: PixelBoxStyle.parchment,
                          onTap: widget.onChipTap,
                        ),
                      ],
                    ),
                    SizedBox(height: grid.px(2)),
                    Align(
                      alignment: Alignment.centerRight,
                      child: PixelButton(
                        key: const ValueKey('fixture_nested_secondary'),
                        label: 'Secondary action on card',
                        variant: PixelButtonVariant.secondary,
                        style: PixelBoxStyle.quietPaper,
                        textColor: PixelPalette.greenDark,
                        onPressed: widget.onSecondaryTap,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: grid.px(3)),
            PixelButton(
              key: const ValueKey('fixture_primary_btn'),
              label: 'Primary action with a longer two-line label',
              expand: true,
              variant: PixelButtonVariant.primary,
              onPressed: widget.onPrimaryTap,
            ),
            SizedBox(height: grid.px(2)),
            Row(
              children: [
                Expanded(
                  child: PixelButton(
                    key: const ValueKey('fixture_ghost_btn'),
                    label: 'Ghost action',
                    variant: PixelButtonVariant.ghost,
                    onPressed: widget.onGhostTap,
                  ),
                ),
                SizedBox(width: grid.px(2)),
                const Expanded(
                  child: PixelButton(
                    key: ValueKey('fixture_disabled_btn'),
                    label: 'Disabled',
                    variant: PixelButtonVariant.primary,
                    onPressed: null,
                  ),
                ),
              ],
            ),
            SizedBox(height: grid.px(2)),
            PixelButton(
              key: const ValueKey('fixture_loading_btn'),
              label: 'Submitting proof',
              expand: true,
              loading: true,
              variant: PixelButtonVariant.primary,
              onPressed: () {},
            ),
            SizedBox(height: grid.px(3)),
            PixelSegmented(
              key: const ValueKey('fixture_segmented'),
              flat: true,
              items: const ['My Look', 'My Vouchers'],
              selectedIndex: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            SizedBox(height: grid.px(3)),
            const PixelTextField(
              key: ValueKey('fixture_text_field'),
              label: 'Destination note',
              hint: 'Write a short tip for fellow travelers',
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if ((Platform.environment['PLAN_137_CAPTURE_DIR'] ?? '').isEmpty) return;
    Future<void> loadFont(String family, String path) async {
      final file = File(path);
      if (!file.existsSync()) return;
      final loader = FontLoader(family);
      final bytes = await file.readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }

    await loadFont('Silkscreen', 'assets/fonts/Silkscreen-Regular.ttf');
    await loadFont('PressStart2P', 'assets/fonts/PressStart2P-Regular.ttf');
    await loadFont('PixelifySans', 'assets/fonts/PixelifySans.ttf');
  });

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'tutorial_seen_shop': 'true',
      'tutorial_seen_home': 'true',
    });
  });

  void setViewport(WidgetTester tester,
      {Size size = const Size(360, 800), double dpr = 2.0}) {
    tester.view.physicalSize = Size(size.width * dpr, size.height * dpr);
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
  }

  testWidgets('WP0 style fixture renders controls, semantics, and nested taps',
      (tester) async {
    setViewport(tester);
    var cardTaps = 0;
    var secondaryTaps = 0;
    var primaryTaps = 0;
    var ghostTaps = 0;
    var chipTaps = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: PixelScope(
          settings: const PixelSettings(reduceMotion: true),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.pixel,
            home: RepaintBoundary(
              key: _captureRootKey,
              child: _StyleFixtureWidget(
                onCardTap: () => cardTaps++,
                onSecondaryTap: () => secondaryTaps++,
                onPrimaryTap: () => primaryTaps++,
                onGhostTap: () => ghostTaps++,
                onChipTap: () => chipTaps++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await _capturePng(tester, 'style_fixture.png');

    // Enclosing card and its nested secondary action fire independently.
    await tester.tap(find.byKey(const ValueKey('fixture_nested_secondary')));
    await tester.pump();
    expect(secondaryTaps, 1);
    expect(cardTaps, 0);

    await tester.tap(find.text('Static information card'));
    await tester.pump();
    expect(cardTaps, 1);
    expect(secondaryTaps, 1);

    await tester.tap(find.byKey(const ValueKey('fixture_primary_btn')));
    await tester.tap(find.byKey(const ValueKey('fixture_ghost_btn')));
    await tester.tap(find.byKey(const ValueKey('fixture_tappable_chip')));
    await tester.pump();
    expect(primaryTaps, 1);
    expect(ghostTaps, 1);
    expect(chipTaps, 1);

    // Passive chip and disabled/loading buttons exist with expected semantics.
    expect(find.byKey(const ValueKey('fixture_passive_chip')), findsOneWidget);
    expect(find.byKey(const ValueKey('fixture_disabled_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('fixture_loading_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('fixture_text_field')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('WP0 Home fixture with promo and sparse stats', (tester) async {
    setViewport(tester);
    final api = _stubApi();
    final promoVersion = AppVersionInfo(
      versionCode: 249,
      versionName: '0.4.22',
      downloadUrl: 'https://example.test/app.apk',
      changelog: 'Fixture',
      promoPanel: const HomePromoPanelConfig(
        campaignId: 'fixture-feedback-137',
        title: 'Share Your Beta Feedback!',
        body: 'Tell us what feels clear and what feels crowded on Home.',
        ctaLabel: 'Open Feedback Form',
        url: 'https://forms.gle/fixture137',
      ),
    );
    final repo = _StubUpdateRepo(promoVersion);
    final router = GoRouter(
      initialLocation: '/dashboard',
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (_, __) => const DashboardScreen(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          updateRepositoryProvider.overrideWithValue(repo),
          startupUpdateControllerProvider.overrideWith(
            (_) => _StubStartup(
              repo,
              StartupGateState(
                  phase: GatePhase.ready, latestVersion: promoVersion),
            ),
          ),
          authProvider.overrideWith(
            (ref) => _StubAuth(
              api,
              ref.watch(authRefreshProvider.notifier),
              _fictionalUser(),
            ),
          ),
          homeTipsStoreProvider.overrideWithValue(_MemoryTipsStore()),
          questProvider.overrideWith((_) => _StubQuests(api)),
          quizRadarProvider.overrideWith((ref) => _StubQuizRadar(ref)),
          campaignProvider.overrideWith((_) => _StubCampaigns(api)),
          submissionProvider.overrideWith((_) => _StubSubmissions(api)),
          spotDiscoveryProvider.overrideWith((ref) => _StubSpots(ref)),
          homeQotdProvider.overrideWith((ref) => _StubQotd(ref)),
          homeDailyProvider.overrideWith(
            (_) async => const HomeDailyState(
              stamps: 3,
              streak: 0,
              nominalStamps: 5,
              claimToday: false,
              claimDay: 1,
              missions: [
                HomeDailyMission(
                  id: 'm1',
                  kind: 'qotd',
                  title: 'Answer today\'s Pangasinan lore question',
                  progress: 0,
                  target: 1,
                  stamps: 2,
                  completed: false,
                ),
              ],
              date: '2026-12-15',
            ),
          ),
          choiceOverviewProvider.overrideWith(
            (_) async => const ChoiceOverview(
              current: null,
              nextOpensAt: null,
              nextClosesAt: null,
              nextTheme: null,
              previous: null,
              notice: null,
              votingEnabled: false,
            ),
          ),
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
          hiddenGemProvider.overrideWith((_) async => const []),
        ],
        child: PixelScope(
          settings: const PixelSettings(reduceMotion: true),
          child: RepaintBoundary(
            key: _captureRootKey,
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.pixel,
              routerConfig: router,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const ValueKey('home_hero_card')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_promo_panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_daily_tasks')), findsOneWidget);

    await _capturePng(tester, 'home_promo_sparse.png');
  });

  testWidgets('WP0 Shop hub and My Inventory fixtures (empty & populated)',
      (tester) async {
    setViewport(tester);
    final api = _stubApi();

    Widget buildShop({
      required Key scopeKey,
      int? initialCategory,
      CosmeticsState cosmetics = const CosmeticsState(),
      VoucherState? vouchers,
    }) {
      return ProviderScope(
        key: scopeKey,
        overrides: [
          apiClientProvider.overrideWithValue(api),
          authProvider.overrideWith(
            (ref) => _StubAuth(
              api,
              ref.watch(authRefreshProvider.notifier),
              _fictionalUser(hasWallet: false),
            ),
          ),
          cosmeticsProvider.overrideWith((ref) => _StubCosmetics(ref, cosmetics)),
          voucherProvider.overrideWith(
            (ref) => _StubVouchers(
              ref,
              vouchers ??
                  VoucherState(vouchers: const [], redeemedVouchers: const []),
            ),
          ),
          shopCategoryProvider.overrideWith((_) => initialCategory),
        ],
        child: PixelScope(
          settings: const PixelSettings(reduceMotion: true),
          child: RepaintBoundary(
            key: _captureRootKey,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.pixel,
              home: const ShopScreen(),
            ),
          ),
        ),
      );
    }

    // 1. Shop hub
    await tester.pumpWidget(
        buildShop(scopeKey: const ValueKey('scope_hub'), initialCategory: null));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('shop_bazaar_awning')), findsOneWidget);
    await _capturePng(tester, 'shop_hub.png');

    // 2. My Inventory — empty My Look & empty My Vouchers
    await tester.pumpWidget(
        buildShop(scopeKey: const ValueKey('scope_empty'), initialCategory: 3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('shop_inv_look')), findsOneWidget);
    expect(find.byKey(const ValueKey('shop_inv_vouchers')), findsOneWidget);
    expect(find.byKey(const ValueKey('shop_owned_empty')), findsOneWidget);
    await _capturePng(tester, 'inventory_look_empty.png');

    await tester.tap(find.byKey(const ValueKey('shop_inv_vouchers')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const ValueKey('shop_redeemed_empty')), findsOneWidget);
    await _capturePng(tester, 'inventory_vouchers_empty.png');

    // 3. My Inventory — populated My Look & populated My Vouchers
    const ownedTitle = CosmeticItem(
      id: 'title-wayfarer',
      kind: 'title',
      name: 'Coastal Wayfarer',
      rarity: 'rare',
      asset: {'text': 'Coastal Wayfarer'},
      owned: true,
      equipped: true,
      buyable: false,
    );
    const ownedColor = CosmeticItem(
      id: 'color-sun',
      kind: 'name_color',
      name: 'Sun Gold Ink',
      rarity: 'common',
      asset: {'color': '#FFB703'},
      owned: true,
      equipped: false,
      buyable: false,
    );
    await tester.pumpWidget(buildShop(
      scopeKey: const ValueKey('scope_populated'),
      initialCategory: 3,
      cosmetics: const CosmeticsState(
        items: [ownedTitle, ownedColor],
        owned: [
          OwnedCosmetic(item: ownedTitle, source: 'purchase'),
          OwnedCosmetic(item: ownedColor, source: 'achievement'),
        ],
      ),
      vouchers: VoucherState(
        vouchers: const [],
        redeemedVouchers: [
          RedeemedVoucherModel(
            voucherId: 'v-1',
            offerTitle: '15% Off Dagupan Bangus Meal',
            merchantName: 'Matutina Seafood',
            costPoints: 120,
            code: 'JDQ-BGS-2026',
            redeemedAt: DateTime.utc(2026, 12, 14),
            usedAt: null,
          ),
          RedeemedVoucherModel(
            voucherId: 'v-2',
            offerTitle: 'Free Mango Shake',
            merchantName: 'Lingayen Bay Cafe',
            costPoints: 60,
            code: 'JDQ-MNG-2025',
            redeemedAt: DateTime.utc(2026, 12, 1),
            usedAt: DateTime.utc(2026, 12, 2),
          ),
        ],
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('shop_owned_title-wayfarer')),
        findsOneWidget);
    await _capturePng(tester, 'inventory_look_populated.png');

    await tester.tap(find.byKey(const ValueKey('shop_inv_vouchers')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(
        find.byKey(const ValueKey('shop_redeemed_JDQ-BGS-2026')), findsOneWidget);
    await _capturePng(tester, 'inventory_vouchers_populated.png');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
