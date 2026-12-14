import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:juanderquest_app/core/dev/test_content.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/search/recent_searches.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/auth/models/user_model.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/dashboard/providers/festival_calendar_provider.dart';
import 'package:juanderquest_app/features/dashboard/providers/home_recommended_quest_provider.dart';
import 'package:juanderquest_app/features/juanchoice/providers/juanchoice_provider.dart';
import 'package:juanderquest_app/features/spots/explore/widgets/explore_spot_card.dart';
import 'package:juanderquest_app/features/spots/explore/widgets/explore_spotlight_row.dart';
import 'package:juanderquest_app/features/spots/models/hidden_gem_model.dart';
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
  }) async {}
}

SpotModel _makeSpot({
  required String id,
  required String name,
  String? slug,
  String municipality = 'Bolinao',
  String? imageUrl = 'https://media.juanderquest.app/spot.jpg',
  String? questId,
}) {
  return SpotModel(
    id: id,
    slug: slug ?? id,
    name: name,
    description: 'Scenic destination in Pangasinan.',
    category: 'nature',
    subcategory: 'waterfalls',
    municipality: municipality,
    address: '$municipality, Pangasinan',
    sourceName: 'LGU $municipality',
    trustLevel: 'lgu_verified',
    gpsLat: 16.38,
    gpsLng: 119.89,
    tags: const ['nature'],
    reasons: const ['Scenic spot'],
    crowdStatus: 'estimated_quiet',
    imageUrl: imageUrl,
    questId: questId,
    likeCount: 12,
  );
}

Widget _spotlightHarness({
  required List<HiddenGemModel> gems,
  SpotModel? featured,
  List<String>? pushedRoutes,
}) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: ExploreSpotlightRow(featured: featured),
          ),
        ),
      ),
      GoRoute(
        path: '/explore/:slug',
        builder: (_, state) {
          final slug = state.pathParameters['slug'] ?? '';
          pushedRoutes?.add('/explore/$slug');
          return Scaffold(body: Text('DETAIL:$slug'));
        },
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      hiddenGemProvider.overrideWith((ref) async => gems),
    ],
    child: MaterialApp.router(
      theme: AppTheme.pixel,
      routerConfig: router,
    ),
  );
}

Widget _exploreHarness({
  required SpotDiscoveryState discoveryState,
  required List<HiddenGemModel> gems,
}) {
  final client = ApiClient(enableRetries: false);
  final user = UserModel(
    id: 'u1',
    seedId: 'seed-1',
    email: 'traveler@juanderquest.app',
    displayName: 'Juan Traveler',
    avatarUrl: '',
    role: 'explorer',
    demoPoints: 100,
  );
  final container = ProviderContainer();
  addTearDown(container.dispose);
  final discoveryNotifier = _TestDiscoveryNotifier(
    container.read(Provider((ref) => ref)),
    discoveryState,
  );

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const SpotExploreScreen(),
      ),
      GoRoute(
        path: '/explore/:slug',
        builder: (_, state) =>
            Scaffold(body: Text('DETAIL:${state.pathParameters['slug']}')),
      ),
    ],
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      apiClientProvider.overrideWithValue(client),
      authProvider.overrideWith((ref) => _InertAuthNotifier(
            ref.watch(apiClientProvider),
            ref.watch(authRefreshProvider.notifier),
            user,
          )),
      spotDiscoveryProvider.overrideWith((ref) => discoveryNotifier),
      choiceSpotlightProvider.overrideWith((ref) async => null),
      hiddenGemProvider.overrideWith((ref) async => gems),
      festivalCalendarProvider.overrideWith((ref, year) async => const []),
      showTestContentProvider.overrideWith((ref) => false),
      recentSearchesProvider
          .overrideWith((ref) => RecentSearchesNotifier(load: false)),
    ],
    child: MaterialApp.router(
      theme: AppTheme.pixel,
      routerConfig: router,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Plan 136 HiddenGemModel v2 parsing', () {
    test('parses enriched featured_hidden_gem_v2 fields', () {
      final gem = HiddenGemModel.fromJson({
        'id': 'spot-bolinao-falls',
        'slug': 'bolinao-falls-1',
        'name': 'Bolinao Falls 1',
        'municipality': 'Bolinao',
        'image_url': 'https://media.juanderquest.app/bolinao.jpg',
        'crowd_status': 'estimated_quiet',
        'is_hidden_gem': true,
        'badge_label': 'FEATURED · HIDDEN GEM',
        'reason': '4.2 km away · Quiet right now',
        'distance_km': 4.2,
        'has_active_quest': true,
      });

      expect(gem.id, 'spot-bolinao-falls');
      expect(gem.slug, 'bolinao-falls-1');
      expect(gem.isHiddenGem, isTrue);
      expect(gem.badgeLabel, 'FEATURED · HIDDEN GEM');
      expect(gem.distanceKm, 4.2);
      expect(gem.hasActiveQuest, isTrue);
      expect(gem.crowdLabel, 'Estimated quiet');
    });

    test('degrades cleanly on legacy payload and non-gem fallback', () {
      final legacy = HiddenGemModel.fromJson({
        'id': 'spot-legacy',
        'name': 'Legacy Spot',
        'municipality': 'Sison',
        'crowd_status': 'unknown',
        'reason': 'Quiet hidden gem to discover',
      });
      expect(legacy.slug, 'spot-legacy');
      expect(legacy.isHiddenGem, isTrue);
      expect(legacy.badgeLabel, 'FEATURED · HIDDEN GEM');
      expect(legacy.distanceKm, isNull);
      expect(legacy.hasActiveQuest, isFalse);

      final landmark = HiddenGemModel.fromJson({
        'id': 'spot-hundred-islands',
        'slug': 'hundred-islands',
        'name': 'Hundred Islands',
        'municipality': 'Alaminos',
        'is_hidden_gem': false,
      });
      expect(landmark.isHiddenGem, isFalse);
      expect(landmark.badgeLabel, 'FEATURED');
    });
  });

  group('Plan 136 hiddenGemProvider passive GPS', () {
    test('sends 2-decimal rounded lat/lng when passive location is available',
        () async {
      final apiClient = ApiClient(enableRetries: false);
      Map<String, dynamic>? capturedQuery;
      apiClient.dio.interceptors.insert(
        0,
        InterceptorsWrapper(
          onRequest: (options, handler) {
            capturedQuery = Map<String, dynamic>.from(options.queryParameters);
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': [
                    {
                      'id': 'spot-bolinao-falls',
                      'slug': 'bolinao-falls-1',
                      'name': 'Bolinao Falls 1',
                      'municipality': 'Bolinao',
                      'crowd_status': 'estimated_quiet',
                      'is_hidden_gem': true,
                      'badge_label': 'FEATURED · HIDDEN GEM',
                      'reason': '4.2 km away · Quiet right now',
                      'distance_km': 4.2,
                      'has_active_quest': true,
                    },
                  ],
                },
              ),
            );
          },
        ),
      );

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(apiClient),
          homeLastKnownLocationProvider.overrideWith(
            (ref) async => (lat: 16.04328, lng: 120.33491),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Warm cached passive location first, matching Explore runtime behavior.
      await container.read(homeLastKnownLocationProvider.future);
      final gems = await container.read(hiddenGemProvider.future);

      expect(capturedQuery, {'lat': 16.04, 'lng': 120.33});
      expect(gems, hasLength(1));
      expect(gems.first.slug, 'bolinao-falls-1');
    });
  });

  group('Plan 136 ExploreSpotlightRow unified card', () {
    testWidgets(
        'renders FEATURED · HIDDEN GEM, reason, distanceKm, QUEST chip, and navigates by slug',
        (tester) async {
      final pushed = <String>[];
      const gem = HiddenGemModel(
        id: 'spot-bolinao-falls',
        slug: 'bolinao-falls-1',
        name: 'Bolinao Falls 1',
        municipality: 'Bolinao',
        crowdStatus: 'estimated_quiet',
        isHiddenGem: true,
        badgeLabel: 'FEATURED · HIDDEN GEM',
        reason: '4.2 km away · Quiet right now',
        distanceKm: 4.2,
        hasActiveQuest: true,
      );

      await tester.pumpWidget(_spotlightHarness(
        gems: const [gem],
        featured: _makeSpot(id: 'spot-other', name: 'Other Spot'),
        pushedRoutes: pushed,
      ));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('explore_spotlight_unified')),
          findsOneWidget);
      expect(find.text('FEATURED · HIDDEN GEM'), findsOneWidget);
      expect(find.text('QUEST'), findsOneWidget);
      expect(find.text('Bolinao Falls 1'), findsOneWidget);
      expect(find.text('Bolinao • 4.2 km'), findsOneWidget);
      expect(find.text('4.2 km away · Quiet right now'), findsOneWidget);
      expect(find.text('Other Spot'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('explore_spotlight_unified')));
      await tester.pumpAndSettle();
      expect(pushed, ['/explore/bolinao-falls-1']);
    });

    testWidgets('falls back to FEATURED badge when isHiddenGem is false',
        (tester) async {
      const landmarkGem = HiddenGemModel(
        id: 'spot-hundred-islands',
        slug: 'hundred-islands',
        name: 'Hundred Islands',
        municipality: 'Alaminos',
        isHiddenGem: false,
        reason: 'Popular coastal destination',
        hasActiveQuest: false,
      );

      await tester.pumpWidget(_spotlightHarness(gems: const [landmarkGem]));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('explore_spotlight_unified')),
          findsOneWidget);
      expect(find.text('FEATURED'), findsOneWidget);
      expect(find.text('FEATURED · HIDDEN GEM'), findsNothing);
      expect(find.text('QUEST'), findsNothing);
      expect(find.text('Hundred Islands'), findsOneWidget);
      expect(find.text('Alaminos'), findsOneWidget);
      expect(find.text('Popular coastal destination'), findsOneWidget);
    });
  });

  group('Plan 136 SpotExploreScreen deduplication', () {
    testWidgets(
        'deduplicates the unified spotlight gem from the Explore feed list below',
        (tester) async {
      final gemSpot = _makeSpot(
        id: 'spot-gem-1',
        slug: 'bolinao-falls-1',
        name: 'Bolinao Falls 1',
        municipality: 'Bolinao',
      );
      final feedSpotA = _makeSpot(
        id: 'spot-feed-a',
        slug: 'lingayen-beach',
        name: 'Lingayen Beach',
        municipality: 'Lingayen',
      );
      final feedSpotB = _makeSpot(
        id: 'spot-feed-b',
        slug: 'tondol-beach',
        name: 'Tondol Beach',
        municipality: 'Anda',
      );

      await tester.pumpWidget(_exploreHarness(
        discoveryState: SpotDiscoveryState(
          spots: [feedSpotA, gemSpot, feedSpotB],
          isInitialLoading: false,
        ),
        gems: const [
          HiddenGemModel(
            id: 'spot-gem-1',
            slug: 'bolinao-falls-1',
            name: 'Bolinao Falls 1',
            municipality: 'Bolinao',
            isHiddenGem: true,
            badgeLabel: 'FEATURED · HIDDEN GEM',
            reason: 'Quiet hidden gem to discover',
            distanceKm: 3.5,
            hasActiveQuest: true,
          ),
        ],
      ));
      await tester.pumpAndSettle();

      // Unified spotlight shows Bolinao Falls 1.
      expect(find.byKey(const ValueKey('explore_spotlight_unified')),
          findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('explore_spotlight_unified')),
          matching: find.text('Bolinao Falls 1'),
        ),
        findsOneWidget,
      );

      // Bolinao Falls 1 must NOT appear as an ordinary ExploreSpotCard below.
      expect(
        find.descendant(
          of: find.byType(ExploreSpotCard),
          matching: find.text('Bolinao Falls 1'),
        ),
        findsNothing,
      );

      // Ordinary feed still renders Lingayen Beach (even though it was the first photo spot).
      expect(
        find.descendant(
          of: find.byType(ExploreSpotCard),
          matching: find.text('Lingayen Beach'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Plan 136 zero-overflow under 2.0x text scale', () {
    const longGem = HiddenGemModel(
      id: 'spot-long-overflow',
      slug: 'mangatarem-citrus-trail',
      name: 'Mangatarem Calamansi & Citrus Orchard Heritage Trail',
      municipality: 'Mangatarem, Pangasinan',
      isHiddenGem: true,
      badgeLabel: 'FEATURED · HIDDEN GEM',
      reason: '4.2 km away · Matches your Nature & Outdoors picks',
      distanceKm: 4.2,
      hasActiveQuest: true,
    );

    for (final entry in <String, Size>{
      '320x568 portrait': const Size(320, 568),
      '568x320 landscape': const Size(568, 320),
    }.entries) {
      testWidgets('no RenderFlex overflow at ${entry.key} with 2.0x text scale',
          (tester) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          errors.add(details);
        };
        addTearDown(() => FlutterError.onError = prevOnError);

        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: entry.value,
              textScaler: const TextScaler.linear(2.0),
            ),
            child: _spotlightHarness(gems: const [longGem]),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('explore_spotlight_unified')),
            findsOneWidget);
        expect(errors, isEmpty,
            reason: errors.map((e) => e.exceptionAsString()).join('\n'));
      });
    }
  });

  test('HiddenGemModel.fromJson resolves relative /api/v1/uploads image_url',
      () {
    final gem = HiddenGemModel.fromJson({
      'id': 'spot-binmaley-church',
      'name': 'Binmaley Church',
      'municipality': 'Binmaley',
      'image_url': '/api/v1/uploads/spot-photos/catalog-binmaley-church.jpg',
    });
    expect(gem.imageUrl, isNotNull);
    expect(gem.imageUrl, startsWith('http'));
    expect(
      gem.imageUrl,
      endsWith('/api/v1/uploads/spot-photos/catalog-binmaley-church.jpg'),
    );
  });
}
