import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/search/recent_searches.dart';
import 'package:go_router/go_router.dart';
import 'package:juanderquest_app/features/spots/theater/theater_backdrop.dart';
import 'package:juanderquest_app/features/spots/explore/widgets/collapsible_spot_photo.dart';
import 'package:juanderquest_app/features/spots/explore/widgets/explore_spot_card.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/dev/test_content.dart';
import 'package:juanderquest_app/core/network/api_failure.dart';
import 'package:juanderquest_app/core/pixel/pixel_feedback.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/auth/models/user_model.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/juanchoice/models/juanchoice_models.dart';
import 'package:juanderquest_app/features/juanchoice/providers/juanchoice_provider.dart';
import 'package:juanderquest_app/features/dashboard/providers/festival_calendar_provider.dart';
import 'package:juanderquest_app/features/spots/models/spot_model.dart';
import 'package:juanderquest_app/features/spots/providers/hidden_gem_provider.dart';
import 'package:juanderquest_app/features/spots/providers/spot_discovery_provider.dart';
import 'package:juanderquest_app/features/spots/screens/spot_explore_screen.dart';

class _InertAuthNotifier extends AuthNotifier {
  _InertAuthNotifier(super.apiClient, super.refreshNotifier, UserModel user) {
    state = AuthState(user: user, token: 'inert_token');
  }

  @override
  Future<void> refreshProfile() async {}
}

class _TestDiscoveryNotifier extends SpotDiscoveryNotifier {
  bool reloadCalled = false;
  SpotModel? toggledSpot;
  final likeCalls = <bool>[];

  _TestDiscoveryNotifier(super.ref, SpotDiscoveryState initialState) {
    state = initialState;
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<void> load({
    String query = '',
    String category = '',
    String intent = '',
    bool refresh = false,
  }) async {
    reloadCalled = true;
  }

  @override
  Future<ApiFailure?> toggleSaved(SpotModel spot) async {
    toggledSpot = spot;
    final next = !spot.saved;
    state = state.copyWith(
      spots: state.spots
          .map((s) => s.id == spot.id ? s.copyWith(saved: next) : s)
          .toList(),
    );
    return null;
  }

  @override
  Future<ApiFailure?> setLiked(SpotModel spot, {required bool liked}) async {
    final live = current(spot);
    if (live.liked == liked) return null;
    likeCalls.add(liked);
    state = state.copyWith(
      spots: state.spots
          .map((s) => s.id == spot.id
              ? s.copyWith(
                  liked: liked, likeCount: s.likeCount + (liked ? 1 : -1))
              : s)
          .toList(),
    );
    return null;
  }
}

SpotModel _makeSpot({
  required String id,
  required String name,
  String? slug,
  String? category,
  String? subcategory,
  String? municipality,
  String? imageUrl,
  String? questId,
  String? sourceName,
  bool saved = false,
  bool isTest = false,
  String? crowdStatus,
  String? trustLevel,
}) {
  return SpotModel(
    id: id,
    slug: slug ?? id,
    name: name,
    description: 'A wonderful destination in Pangasinan with historic value.',
    category: category ?? 'nature',
    subcategory: subcategory ?? 'general',
    municipality: municipality ?? 'Lingayen',
    address: 'Capitol Complex, Lingayen',
    sourceName: sourceName ?? 'LGU Lingayen',
    trustLevel: trustLevel ?? 'lgu_verified',
    gpsLat: 16.02,
    gpsLng: 120.23,
    tags: const ['beach'],
    reasons: const ['Scenic spot'],
    crowdStatus: crowdStatus ?? 'estimated_quiet',
    questId: questId,
    imageUrl: imageUrl,
    saved: saved,
    isTest: isTest,
  );
}

Widget _buildHarness({
  required _TestDiscoveryNotifier discoveryNotifier,
  ChoiceSpotlight? spotlight,
  List<String>? pushedRoutes,
  bool showTest = false,
}) {
  final testClient = ApiClient(enableRetries: false);
  final user = UserModel(
    id: 'user-traveler-1',
    seedId: 'seed-1',
    email: 'traveler@juanderquest.app',
    displayName: 'Traveler One',
    avatarUrl: '',
    role: 'explorer',
    demoPoints: 100,
  );

  final router = GoRouter(
    initialLocation: '/explore',
    routes: [
      GoRoute(
        path: '/explore',
        builder: (_, __) => const SpotExploreScreen(),
        routes: [
          GoRoute(
            path: ':slug',
            builder: (_, state) {
              pushedRoutes?.add('/explore/${state.pathParameters['slug']}');
              return Scaffold(
                body: Text('ROUTE:/explore/${state.pathParameters['slug']}'),
              );
            },
          ),
        ],
      ),
      GoRoute(
        path: '/quests/:id',
        builder: (_, state) {
          pushedRoutes?.add('/quests/${state.pathParameters['id']}');
          return Scaffold(
            body: Text('ROUTE:/quests/${state.pathParameters['id']}'),
          );
        },
      ),
      GoRoute(
        path: '/choice',
        builder: (_, __) {
          pushedRoutes?.add('/choice');
          return const Scaffold(body: Text('ROUTE:/choice'));
        },
      ),
      GoRoute(
        path: '/search',
        builder: (_, __) {
          pushedRoutes?.add('/search');
          return const Scaffold(body: Text('ROUTE:/search'));
        },
      ),
      GoRoute(
        path: '/trail',
        builder: (_, __) {
          pushedRoutes?.add('/trail');
          return const Scaffold(body: Text('ROUTE:/trail'));
        },
      ),
      GoRoute(
        path: '/map/add-spot',
        builder: (_, __) {
          pushedRoutes?.add('/map/add-spot');
          return const Scaffold(body: Text('ROUTE:/map/add-spot'));
        },
      ),
    ],
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      apiClientProvider.overrideWithValue(testClient),
      authProvider.overrideWith((ref) => _InertAuthNotifier(
            ref.watch(apiClientProvider),
            ref.watch(authRefreshProvider.notifier),
            user,
          )),
      spotDiscoveryProvider.overrideWith((ref) => discoveryNotifier),
      choiceSpotlightProvider.overrideWith((ref) => spotlight),
      hiddenGemProvider.overrideWith((ref) async => const []),
      festivalCalendarProvider.overrideWith((ref, year) async => const []),
      showTestContentProvider.overrideWith((ref) => showTest),
      recentSearchesProvider
          .overrideWith((ref) => RecentSearchesNotifier(load: false)),
    ],
    child: MaterialApp.router(
      theme: AppTheme.pixel,
      routerConfig: router,
    ),
  );
}

Future<void> _scrollTo(WidgetTester tester, Finder finder,
    {int maxDrags = 30, double dy = -250}) async {
  for (var i = 0; i < maxDrags; i++) {
    if (finder.evaluate().isNotEmpty) {
      final center = tester.getCenter(finder.first);
      if (center.dy > 50 && center.dy < 550) return;
    }
    await tester.drag(find.byType(ListView), Offset(0, dy));
    await tester.pumpAndSettle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Explore Feed Screen Widget Tests', () {
    testWidgets('featured card shows when a spot with photo exists',
        (tester) async {
      final spotWithPhoto = _makeSpot(
        id: 's1',
        name: 'Lingayen Beach',
        imageUrl: 'https://images.unsplash.com/photo-beach',
      );
      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        SpotDiscoveryState(spots: [spotWithPhoto], isInitialLoading: false),
      );

      await tester.pumpWidget(_buildHarness(discoveryNotifier: notifier));
      await tester.pumpAndSettle();

      // Plan 136: unified spotlight card falls back to FEATURED when highlights are empty.
      expect(find.byKey(const ValueKey('explore_spotlight_unified')),
          findsOneWidget);
      expect(find.text('FEATURED'), findsOneWidget);
      expect(find.text('Lingayen Beach'), findsWidgets);
    });

    testWidgets(
        'tapping a card photo opens the spot (Plan 126e: no double-tap like)',
        (tester) async {
      // Plan 98: a photo that fails collapses, so serve one that keeps loading
      // (its frame stays, like a real photo's).
      debugNetworkImageHttpClientProvider = _LoadingHttpClient.new;
      final pushedRoutes = <String>[];
      final spot = _makeSpot(
        id: 's-dbl',
        name: 'Tondol Beach',
        imageUrl: 'https://images.unsplash.com/photo-tondol',
      );
      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        // The first photo spot becomes the featured card; the second is a
        // regular Explore card.
        SpotDiscoveryState(spots: [
          _makeSpot(
            id: 's-feat',
            name: 'Featured Beach',
            imageUrl: 'https://images.unsplash.com/photo-feat',
          ),
          spot,
        ], isInitialLoading: false),
      );
      await tester.pumpWidget(_buildHarness(
        discoveryNotifier: notifier,
        pushedRoutes: pushedRoutes,
      ));
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Tondol Beach'));
      final photo = find.descendant(
        of: find.byType(ExploreSpotCard),
        matching: find.byType(CollapsibleSpotPhoto),
      );
      expect(
        find.descendant(
          of: find.byType(ExploreSpotCard),
          matching: find.byType(TheaterDoubleTapHearts),
        ),
        findsNothing,
      );
      await _scrollTo(tester, photo.last);
      await tester.tap(photo.last);
      await tester.pumpAndSettle();

      expect(notifier.likeCalls, isEmpty);
      expect(pushedRoutes.where((r) => r.startsWith('/explore/')), isNotEmpty);
      debugNetworkImageHttpClientProvider = null;
    });

    testWidgets('featured card does not show when no spot has a photo',
        (tester) async {
      final spotNoPhoto = _makeSpot(
        id: 's2',
        name: 'Hidden Cave',
        imageUrl: null,
      );
      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        SpotDiscoveryState(spots: [spotNoPhoto], isInitialLoading: false),
      );

      await tester.pumpWidget(_buildHarness(discoveryNotifier: notifier));
      await tester.pumpAndSettle();

      expect(find.text('FEATURED DESTINATION'), findsNothing);
      await _scrollTo(tester, find.text('Hidden Cave'));
      expect(find.text('Hidden Cave'), findsWidgets);
    });

    testWidgets('JuanChoice card sits at the computed index and buttons work',
        (tester) async {
      final pushedRoutes = <String>[];
      final spots = List.generate(
        5,
        (i) => _makeSpot(
          id: 'spot-$i',
          name: 'Spot Number $i',
          slug: 'spot-$i',
        ),
      );

      final spotlight = ChoiceSpotlight(
        campaignId: 'bangus-fest-2026',
        theme: 'Best Pangasinan Seafood',
        expiresAt: DateTime.now().add(const Duration(days: 3)),
        winnerSpotIds: {'spot-4'},
      );

      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        SpotDiscoveryState(spots: spots, isInitialLoading: false),
      );

      await tester.pumpWidget(_buildHarness(
        discoveryNotifier: notifier,
        spotlight: spotlight,
        pushedRoutes: pushedRoutes,
      ));
      await tester.pumpAndSettle();

      final spotlightTitle = find.text('JUANCHOICE SPOTLIGHT');
      await _scrollTo(tester, spotlightTitle);
      expect(spotlightTitle, findsOneWidget);
      expect(find.text('Best Pangasinan Seafood'), findsOneWidget);

      // Tap "SEE FINAL RESULTS" link first
      final seeResultsBtn = find.text('SEE FINAL RESULTS ›');
      await _scrollTo(tester, seeResultsBtn);
      expect(seeResultsBtn, findsOneWidget);
      await tester.tap(seeResultsBtn);
      await tester.pumpAndSettle();
      expect(pushedRoutes, contains('/choice'));

      // Pop back from /choice to return to feed
      final nav = tester.state<NavigatorState>(find.byType(Navigator).last);
      nav.pop();
      await tester.pumpAndSettle();

      // Tap winner destination button inside JuanChoice ('SPOT NUMBER 4 · LINGAYEN')
      final winnerBtn = find.text('SPOT NUMBER 4 · LINGAYEN');
      await _scrollTo(tester, winnerBtn);
      expect(winnerBtn, findsOneWidget);
      await tester.tap(winnerBtn);
      await tester.pumpAndSettle();
      expect(pushedRoutes, contains('/explore/spot-4'));
    });

    testWidgets('action buttons work: like, save, PLAY QUEST, and card tap',
        (tester) async {
      final pushedRoutes = <String>[];
      final spot = _makeSpot(
        id: 'spot-interactive',
        name: 'Interactive Spot',
        slug: 'interactive-spot',
        questId: 'quest-999',
        sourceName: 'Tourism Board',
      );

      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        SpotDiscoveryState(spots: [spot], isInitialLoading: false),
      );

      await tester.pumpWidget(_buildHarness(
        discoveryNotifier: notifier,
        pushedRoutes: pushedRoutes,
      ));
      await tester.pumpAndSettle();

      // Plan 75m: the credit moved to the spot page's end panel.
      expect(find.text('SHARED BY TOURISM BOARD'), findsNothing);

      // 1. Plan 93b WP-13: the like count is the server's (0 here), and the
      //    tap goes through the shared provider.
      final likeBtn =
          find.byKey(const ValueKey('explore_like_spot-interactive'));
      await _scrollTo(tester, likeBtn);
      expect(likeBtn, findsOneWidget);
      expect(find.descendant(of: likeBtn, matching: find.text('0')),
          findsOneWidget);
      await tester.tap(likeBtn);
      await tester.pump();
      expect(find.descendant(of: likeBtn, matching: find.text('1')),
          findsOneWidget);
      expect(notifier.likeCalls, [true]);

      // 2. Save button tap
      final saveBtn = find.bySemanticsLabel('Save bookmark');
      await _scrollTo(tester, saveBtn);
      expect(saveBtn, findsOneWidget);
      await tester.tap(saveBtn);
      await tester.pump();
      expect(notifier.toggledSpot?.id, equals('spot-interactive'));

      // 3. Plan 75m: no report flag on the card; "Report a problem" is on
      //    the spot page (theater_end_report_btn).
      expect(find.bySemanticsLabel('Report problem'), findsNothing);

      // 4. Plan 105: PLAY QUEST button removed; trophy quest row shown and
      //    save sits on the right end of the action row.
      expect(find.text('PLAY QUEST'), findsNothing);
      expect(
        find.byKey(const ValueKey('explore_quest_row_spot-interactive')),
        findsOneWidget,
      );
      final saveKeyFinder =
          find.byKey(const ValueKey('explore_save_spot-interactive'));
      expect(
        tester.getTopLeft(saveKeyFinder).dx,
        greaterThan(tester.getTopRight(likeBtn).dx),
      );

      // 5. Card tap navigates to /explore/:slug
      final cardTapTarget = find.text('Interactive Spot');
      await _scrollTo(tester, cardTapTarget);
      expect(cardTapTarget, findsWidgets);
      await tester.tap(cardTapTarget.first);
      await tester.pumpAndSettle();
      expect(pushedRoutes, contains('/explore/interactive-spot'));
    });

    testWidgets('non-quest cards have no VIEW SPOT; the post opens the place',
        (tester) async {
      final pushedRoutes = <String>[];
      final spot = _makeSpot(
        id: 'plain-spot',
        name: 'Plain Cove',
        slug: 'plain-cove',
      );
      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        SpotDiscoveryState(spots: [spot], isInitialLoading: false),
      );

      await tester.pumpWidget(_buildHarness(
        discoveryNotifier: notifier,
        pushedRoutes: pushedRoutes,
      ));
      await tester.pumpAndSettle();

      // Owner 2026-11-16: no VIEW SPOT button.
      expect(find.byKey(const ValueKey('explore_view_spot_plain-spot')),
          findsNothing);
      expect(find.text('VIEW SPOT >'), findsNothing);
      // Like and save share one row.
      final like = find.byKey(const ValueKey('explore_like_plain-spot'));
      final save = find.byKey(const ValueKey('explore_save_plain-spot'));
      await _scrollTo(tester, like);
      expect(tester.getCenter(save).dy,
          moreOrLessEquals(tester.getCenter(like).dy, epsilon: 1));
      // Tapping the post (its town line) opens the place.
      await tester.tap(find.textContaining('·').first);
      await tester.pumpAndSettle();
      expect(pushedRoutes, contains('/explore/plain-cove'));
    });

    testWidgets('badges show at the top right and explain themselves',
        (tester) async {
      final spot = _makeSpot(
        id: 'badge-spot',
        name: 'Badge Bay',
        slug: 'badge-bay',
        questId: 'quest-1',
      );
      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        SpotDiscoveryState(spots: [spot], isInitialLoading: false),
      );
      await tester.pumpWidget(_buildHarness(discoveryNotifier: notifier));
      await tester.pumpAndSettle();

      final quest = find.byKey(const ValueKey('explore_badge_quest'));
      await _scrollTo(tester, quest);
      expect(quest, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('explore_badges')));
      await tester.pumpAndSettle();
      expect(find.text('Has a quest'), findsOneWidget);
      expect(find.text('There is a quest you can play here.'), findsOneWidget);
    });

    // Design system usability rule (2026-11-17): every tap target is at
    // least 48 x 48.
    testWidgets('every Explore tap target is at least 48 wide and 36 tall',
        (tester) async {
      final spot = _makeSpot(
        id: 'spot-targets',
        name: 'Target Spot',
        slug: 'target-spot',
        questId: 'quest-1',
      );
      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        SpotDiscoveryState(spots: [spot], isInitialLoading: false),
      );
      await tester.pumpWidget(_buildHarness(discoveryNotifier: notifier));
      await tester.pumpAndSettle();
      // Owner 2026-11-17: the post's like and save are wide, short targets
      // so the action row stays compact.
      await expectLater(
        tester,
        meetsGuideline(const MinimumTapTargetGuideline(
          size: Size(48, 36),
          link: 'design system: usability rules',
        )),
      );
    });

    // Owner 2026-11-18 (v0.3.3): search lives inside Explore. Tap the box:
    // recent searches; type: live matches that tolerate typos.
    testWidgets('search happens inside Explore with recents and typo matches',
        (tester) async {
      final pushedRoutes = <String>[];
      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        SpotDiscoveryState(
          spots: [
            _makeSpot(
                id: 's1',
                name: 'Hundred Islands',
                slug: 'hundred',
                municipality: 'Alaminos'),
            _makeSpot(
                id: 's2',
                name: 'Patar White Beach',
                slug: 'patar',
                municipality: 'Bolinao'),
          ],
          isInitialLoading: false,
        ),
      );
      await tester.pumpWidget(_buildHarness(
        discoveryNotifier: notifier,
        pushedRoutes: pushedRoutes,
      ));
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('explore_search_results')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('explore_search_field')));
      await tester.pumpAndSettle();
      expect(pushedRoutes, isNot(contains('/search')));
      expect(find.byKey(const ValueKey('explore_search_hint')), findsOneWidget);

      await tester.enterText(
          find.byKey(const ValueKey('explore_search_field')), 'hundered');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('explore_search_result_0')),
          findsOneWidget);
      expect(
          find.byKey(const ValueKey('explore_search_result_1')), findsNothing);
      expect(find.text('1 PLACE'), findsOneWidget);

      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('explore_search_close')));
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('explore_search_results')), findsNothing);

      // The submitted search is now a recent one; tapping it searches again.
      await tester.tap(find.byKey(const ValueKey('explore_search_field')));
      await tester.pumpAndSettle();
      expect(find.text('RECENT SEARCHES'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('explore_recent_0')));
      await tester.pumpAndSettle();
      expect(find.text('1 PLACE'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('explore_search_result_0')));
      await tester.pumpAndSettle();
      expect(pushedRoutes, contains('/explore/hundred'));
    });

    testWidgets('Filters from a search opens the filter page with the words',
        (tester) async {
      final pushedRoutes = <String>[];
      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        const SpotDiscoveryState(spots: [], isInitialLoading: false),
      );
      await tester.pumpWidget(_buildHarness(
        discoveryNotifier: notifier,
        pushedRoutes: pushedRoutes,
      ));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('explore_search_field')), 'beach');
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('explore_search_empty')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('explore_more_filters')));
      await tester.pumpAndSettle();
      expect(pushedRoutes, contains('/search'));
    });

    testWidgets('loading state displays PixelLoader', (tester) async {
      final loadingNotifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        const SpotDiscoveryState(spots: [], isInitialLoading: true),
      );
      await tester
          .pumpWidget(_buildHarness(discoveryNotifier: loadingNotifier));
      await tester.pump();
      expect(find.byType(PixelLoader), findsWidgets);
    });

    testWidgets('error state displays web wording and allows retry',
        (tester) async {
      final errorNotifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        const SpotDiscoveryState(
          spots: [],
          isInitialLoading: false,
          failure: ApiFailure(
            code: 'network_error',
            message: 'Network timeout connecting to server',
          ),
        ),
      );
      await tester.pumpWidget(_buildHarness(discoveryNotifier: errorNotifier));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('Failed to load feed'));
      expect(find.text('Failed to load feed'), findsOneWidget);
      expect(find.text('Network timeout connecting to server'), findsOneWidget);
      final retryBtn = find.text('TRY AGAIN');
      expect(retryBtn, findsOneWidget);
      await tester.tap(retryBtn);
      await tester.pump();
      expect(errorNotifier.reloadCalled, isTrue);
    });

    testWidgets('empty state displays web wording', (tester) async {
      final emptyNotifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        const SpotDiscoveryState(spots: [], isInitialLoading: false),
      );
      await tester.pumpWidget(_buildHarness(discoveryNotifier: emptyNotifier));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('No destinations found in feed'));
      expect(find.text('No destinations found in feed'), findsOneWidget);
      expect(
        find.text(
            'The community feed could not find active destinations matching your filter.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'infinite scroll auto-pages items and caught-up message displays',
        (tester) async {
      // Create 15 spots
      final spots = List.generate(
        15,
        (i) => _makeSpot(
          id: 'paged-$i',
          name: 'Paged Spot $i',
          slug: 'paged-$i',
        ),
      );

      final notifier = _TestDiscoveryNotifier(
        ProviderContainer().read(Provider((ref) => ref)),
        SpotDiscoveryState(spots: spots, isInitialLoading: false),
      );

      await tester.pumpWidget(_buildHarness(discoveryNotifier: notifier));
      await tester.pumpAndSettle();

      // Initially, Paged Spot 0 is visible and LOAD MORE button is gone
      await _scrollTo(tester, find.text('Paged Spot 0'));
      expect(find.text('Paged Spot 0'), findsWidgets);
      expect(find.text('LOAD MORE'), findsNothing);
      expect(find.text('Paged Spot 14'), findsNothing);

      // Drag down to trigger infinite scroll auto-paging without settling on the infinite spinner
      await tester.dragUntilVisible(
        find.text('Paged Spot 14'),
        find.byType(ListView),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();

      // Scroll to Paged Spot 14 after auto-paging
      expect(find.text('Paged Spot 14'), findsWidgets);

      // Caught up message
      final caughtUpText =
          find.text("You're all caught up!");
      await _scrollTo(tester, caughtUpText);
      expect(caughtUpText, findsOneWidget);
    });
  });
}

/// An HttpClient whose requests never finish: network images stay loading.
class _LoadingHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) =>
      Completer<HttpClientRequest>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
