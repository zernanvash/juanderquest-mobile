import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/pixel/generated/designer_art.g.dart';
import 'package:juanderquest_app/core/pixel/pixel_box.dart';
import 'package:juanderquest_app/core/pixel/pixel_frame.dart';
import 'package:juanderquest_app/core/pixel/pixel_grid.dart';
import 'package:juanderquest_app/core/pixel/pixel_nav.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/core/widgets/quest_card.dart';
import 'package:juanderquest_app/features/auth/models/user_model.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/dashboard/providers/home_dashboard_providers.dart';
import 'package:juanderquest_app/features/dashboard/widgets/main_menu_overlay.dart';
import 'package:juanderquest_app/features/juanchoice/models/juanchoice_models.dart';
import 'package:juanderquest_app/features/juanchoice/providers/juanchoice_provider.dart';
import 'package:juanderquest_app/features/quests/models/quest_model.dart';
import 'package:juanderquest_app/features/quests/providers/quest_provider.dart';
import 'package:juanderquest_app/features/quests/screens/quest_list_screen.dart';
import 'package:juanderquest_app/features/spots/explore/widgets/explore_spot_card.dart';
import 'package:juanderquest_app/features/spots/models/spot_model.dart';
import 'package:juanderquest_app/features/submissions/providers/submission_provider.dart';

class _StubAuth extends AuthNotifier {
  _StubAuth(super.apiClient, super.refreshNotifier, UserModel user) {
    state = AuthState(user: user, token: 'tok');
  }
  @override
  Future<void> refreshProfile() async {}
}

class _StubQuests extends QuestNotifier {
  _StubQuests(super.apiClient, QuestState initial) {
    state = initial;
  }
  int fetchCalls = 0;
  @override
  Future<void> fetchQuests({String? category}) async {
    fetchCalls++;
  }
}

class _StubSubmissions extends SubmissionNotifier {
  _StubSubmissions(super.apiClient) {
    state = SubmissionState(submissions: const [], isLoading: false);
  }
  @override
  Future<void> fetchSubmissions({bool force = false}) async {}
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

UserModel _user() => UserModel(
      id: 'u-wp34',
      seedId: 'u-wp34',
      displayName: 'Ana Santos',
      email: 'ana@example.test',
      avatarUrl: '',
      role: 'explorer',
      demoPoints: 200,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'tutorial_seen_quests': 'true',
      'tutorial_seen_profile': 'true',
    });
  });

  group('Plan 137a — Bamboo bars across 320/360/412 dp and 568x320 landscape',
      () {
    for (final (label, size, dpr) in const [
      ('320x568 portrait', Size(320, 568), 2.0),
      ('360x800 portrait', Size(360, 800), 2.0),
      ('412x915 portrait', Size(412, 915), 2.625),
      ('568x320 landscape', Size(568, 320), 2.0),
    ]) {
      testWidgets(
          'bamboo rails centered & unstretched and Menu toggles from all 4 tabs at $label',
          (tester) async {
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize =
            Size(size.width * dpr, size.height * dpr);
        addTearDown(tester.view.reset);

        const titles = ['JuanderQuest', 'Explore', 'Traveler Shop', 'Passport'];
        var tab = 0;
        var menuOpen = false;

        await tester.pumpWidget(
          ProviderScope(
            child: PixelScope(
              settings: const PixelSettings(reduceMotion: true),
              child: MaterialApp(
                theme: AppTheme.pixel,
                home: MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    devicePixelRatio: dpr,
                    padding: const EdgeInsets.only(bottom: 24),
                    disableAnimations: true,
                  ),
                  child: StatefulBuilder(
                    builder: (context, setState) => Scaffold(
                      body: Column(
                        children: [
                          PixelAppBar(title: titles[tab], isTab: true),
                          const Expanded(child: SizedBox.expand()),
                        ],
                      ),
                      bottomNavigationBar: PixelHotbar(
                        index: tab,
                        onTap: (i) => setState(() {
                          tab = i;
                          menuOpen = false;
                        }),
                        center: PixelMenuButton(
                          open: menuOpen,
                          onPressed: () =>
                              setState(() => menuOpen = !menuOpen),
                        ),
                        items: const [
                          PixelHotbarItem(
                              label: 'Home', icon: DesignerArt.navHome),
                          PixelHotbarItem(
                              label: 'Explore', icon: DesignerArt.navExplore),
                          PixelHotbarItem(
                              label: 'Shop', icon: DesignerArt.navShop),
                          PixelHotbarItem(
                              label: 'Profile', icon: DesignerArt.navProfile),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        for (var t = 0; t < titles.length; t++) {
          if (t > 0) {
            await tester.tap(find.text(const [
              'Home',
              'Explore',
              'Shop',
              'Profile',
            ][t]));
            await tester.pump();
          }
          for (final key in const [
            'pixel_app_bar_border',
            'pixel_hotbar_border',
          ]) {
            final strip = find.byKey(ValueKey(key));
            final clip = tester.getRect(strip);
            final img =
                find.descendant(of: strip, matching: find.byType(Image));
            final sprite = tester.getRect(img);
            expect(clip.width, closeTo(size.width, 0.01));
            expect(
                clip.height * dpr, closeTo(PixelFrameStrip.height * dpr.round(), 0.01));
            expect(sprite.width * dpr,
                closeTo(PixelFrameStrip.width * dpr.round(), 0.01));
            expect(sprite.center.dx, closeTo(clip.center.dx, 0.01));
          }
          final face = find.descendant(
            of: find.byType(PixelMenuButton),
            matching: find.byType(PixelPanel),
          );
          final hit = find.byKey(const ValueKey('hotbar_menu_button'));
          expect(
            tester.getCenter(face),
            within(distance: 0.01, from: tester.getCenter(hit)),
          );
          // Open and close menu from this tab.
          await tester.tap(hit);
          await tester.pump();
          expect(menuOpen, isTrue);
          await tester.tap(hit);
          await tester.pump();
          expect(menuOpen, isFalse);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Plan 137 WP3 — Landscape scrollable Main Menu', () {
    testWidgets(
        'MainMenuOverlay scrolls inside 568x320 landscape so last command (PRACTICE GAMES) is reachable without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(568, 320);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var open = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeNearbyQuizProvider.overrideWith((_) async =>
                const HomeNearbyQuizzes(items: [], origin: 'test')),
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
          ],
          child: PixelScope(
            settings: const PixelSettings(reduceMotion: true),
            child: MaterialApp(
              theme: AppTheme.pixel,
              home: StatefulBuilder(
                builder: (context, setState) => Scaffold(
                  body: Stack(
                    children: [
                      const SizedBox.expand(),
                      Positioned.fill(
                        child: MainMenuOverlay(
                          open: open,
                          onClose: () => setState(() => open = false),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Scroll inside main_menu_scroll to reveal PRACTICE GAMES.
      final scrollable = find.descendant(
        of: find.byKey(const ValueKey('main_menu_scroll')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('home_tile_arcade')),
        80,
        scrollable: scrollable,
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('home_tile_arcade')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Plan 137 WP4 — ExploreSpotCard & Quests consistency', () {
    testWidgets(
        'ExploreSpotCard renders wrapping sentence-case recommendation without FittedBox and isolates card, like, and save taps',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var cardTaps = 0;
      var likeTaps = 0;
      var saveTaps = 0;

      const spot = SpotModel(
        id: 'spot-137',
        slug: 'patar-beach',
        name: 'Patar White Sand Beach',
        description: 'Golden sand shoreline in Bolinao.',
        category: 'beach',
        subcategory: 'coast',
        municipality: 'Bolinao',
        address: 'Patar, Bolinao, Pangasinan',
        sourceName: 'LGU',
        trustLevel: 'lgu_verified',
        gpsLat: 16.31,
        gpsLng: 119.78,
        tags: ['beach'],
        reasons: ['Popular with weekend travelers from Pangasinan'],
      );

      await tester.pumpWidget(
        ProviderScope(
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
                    child: ExploreSpotCard(
                      spot: spot,
                      likeCount: 12,
                      isLiked: false,
                      isSaved: false,
                      onTapCard: () => cardTaps++,
                      onToggleLike: () => likeTaps++,
                      onToggleSave: () => saveTaps++,
                      onPlayQuest: null,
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

      final reasonFinder = find.byKey(const ValueKey('explore_reason_spot-137'));
      expect(reasonFinder, findsOneWidget);
      final reasonText = tester.widget<Text>(reasonFinder);
      expect(reasonText.data, 'LGU verified');
      expect(reasonText.maxLines, 2);

      await tester.tap(find.byKey(const ValueKey('explore_like_spot-137')));
      await tester.tap(find.byKey(const ValueKey('explore_save_spot-137')));
      await tester.tap(find.text('Patar White Sand Beach'));
      await tester.pump();
      expect(likeTaps, 1);
      expect(saveTaps, 1);
      expect(cardTaps, 1);
    });

    testWidgets(
        'QuestListScreen labels loader and shows clean retry state without question mark icon',
        (tester) async {
      final api = _stubApi();
      late _StubQuests questsStub;

      // Loading state
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('q_loading'),
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(
              (ref) => _StubAuth(
                  api, ref.watch(authRefreshProvider.notifier), _user()),
            ),
            questProvider.overrideWith(
              (_) => questsStub =
                  _StubQuests(api, QuestState(quests: const [], isLoading: true)),
            ),
            submissionProvider.overrideWith((_) => _StubSubmissions(api)),
          ],
          child: PixelScope(
            settings: const PixelSettings(reduceMotion: true),
            child: MaterialApp(
              theme: AppTheme.pixel,
              home: const QuestListScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('my_quests_list_loading')), findsOneWidget);
      expect(find.text('Loading quests…'), findsOneWidget);

      // Error state
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('q_error'),
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(
              (ref) => _StubAuth(
                  api, ref.watch(authRefreshProvider.notifier), _user()),
            ),
            questProvider.overrideWith(
              (_) => questsStub = _StubQuests(
                api,
                QuestState(
                  quests: const [],
                  isLoading: false,
                  error: 'Network error',
                ),
              ),
            ),
            submissionProvider.overrideWith((_) => _StubSubmissions(api)),
          ],
          child: PixelScope(
            settings: const PixelSettings(reduceMotion: true),
            child: MaterialApp(
              theme: AppTheme.pixel,
              home: const QuestListScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('my_quests_list_error')), findsOneWidget);
      expect(find.text("Couldn't load quests"), findsOneWidget);

      final beforeCalls = questsStub.fetchCalls;
      await tester.tap(find.byKey(const ValueKey('my_quests_retry_button')));
      await tester.pump();
      expect(questsStub.fetchCalls, beforeCalls + 1);
    });

    testWidgets(
        'QuestCard reserves one primary raised action (View quest) while Directions stays flat secondary',
        (tester) async {
      final quest = QuestModel(
        id: 'q-137',
        title: 'Bolinao Lighthouse Heritage Walk',
        description: 'Visit the historic lighthouse and submit a photo.',
        category: 'heritage',
        locationName: 'Bolinao, Pangasinan',
        gpsLat: 16.308,
        gpsLng: 119.786,
        radiusMeters: 100,
        rewardPoints: 75,
        markerImageUrl: '',
      );

      await tester.pumpWidget(
        ProviderScope(
          child: PixelScope(
            settings: const PixelSettings(reduceMotion: true),
            child: MaterialApp(
              theme: AppTheme.pixel,
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: QuestCard(
                    quest: quest,
                    status: 'AVAILABLE',
                    onTap: () {},
                    onDirections: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final dirPanel = tester.widget<PixelPanel>(
        find.descendant(
          of: find.byKey(const ValueKey('quest_directions_q-137')),
          matching: find.byType(PixelPanel),
        ),
      );
      final openPanel = tester.widget<PixelPanel>(
        find.descendant(
          of: find.byKey(const ValueKey('quest_open_q-137')),
          matching: find.byType(PixelPanel),
        ),
      );
      expect(dirPanel.style.shadowPx, 0);
      expect(dirPanel.style.bevel, isFalse);
      expect(openPanel.style.shadowPx, 1);
      expect(openPanel.style.bevel, isTrue);
    });
  });
}
