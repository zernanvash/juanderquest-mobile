import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/services/push_service.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/auth/models/user_model.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/cultural_quizzes/models/cultural_quiz_model.dart';
import 'package:juanderquest_app/features/cultural_quizzes/providers/cultural_quiz_provider.dart';
import 'package:juanderquest_app/features/cultural_quizzes/screens/cultural_quiz_detail_screen.dart';
import 'package:juanderquest_app/features/map/engine/jdq_map.dart';
import 'package:juanderquest_app/features/map/engine/maplibre_jdq_map.dart';
import 'package:juanderquest_app/features/merchant/screens/merchant_dashboard_screen.dart';
import 'package:juanderquest_app/features/plaza/plaza_provider.dart';
import 'package:juanderquest_app/features/plaza/plaza_screen.dart';
import 'package:juanderquest_app/features/profile/screens/affiliate_application_screen.dart';
import 'package:juanderquest_app/features/spots/models/spot_model.dart';
import 'package:juanderquest_app/features/spots/screens/spot_detail_screen.dart';
import 'package:juanderquest_app/features/spots/widgets/spot_community_section.dart';
import 'package:latlong2/latlong.dart';

final _meUser = UserModel(
  id: 'u-author',
  seedId: 'u-author',
  displayName: 'Maria Santos',
  email: 'maria@example.test',
  avatarUrl: '',
  role: 'traveler',
  demoPoints: 100,
);

class _FakeAuth extends AuthNotifier {
  _FakeAuth(super.apiClient, super.refreshNotifier, {UserModel? user}) {
    state = AuthState(user: user ?? _meUser, token: 'tok');
  }

  @override
  Future<void> refreshProfile() async {}
}

class _FakeFeed extends PlazaFeedNotifier {
  _FakeFeed() : super(ApiClient()) {
    state = const AsyncValue.data([]);
  }

  @override
  Future<void> loadFeed({bool reset = false, bool quiet = false}) async {}

  @override
  void setScope(String newScope) {}
}

class _FakePush extends PushService {
  _FakePush() : super(ApiClient());

  @override
  Future<bool> hasAskedPermission() async => true;
}

ApiClient _mockApi(
  Map<String, Object?> routes, {
  void Function(RequestOptions)? onRequest,
}) {
  final api = ApiClient(enableRetries: false);
  api.dio.interceptors.insert(
    0,
    InterceptorsWrapper(onRequest: (options, handler) {
      onRequest?.call(options);
      final key = '${options.method} ${options.path}';
      final reply = routes[key];
      if (reply is Response) {
        handler.reject(DioException(
          requestOptions: options,
          response: reply,
          type: DioExceptionType.badResponse,
        ));
        return;
      }
      handler.resolve(Response(
        requestOptions: options,
        statusCode: 200,
        data: reply ?? {'success': true, 'data': null},
      ));
    }),
  );
  return api;
}

void main() {
  testWidgets('#39: Plaza standings renders podium when entries is empty',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        plazaFeedProvider.overrideWith((ref) => _FakeFeed()),
        plazaStandingsProvider.overrideWith((ref, arg) async => {
              'podium': [
                {
                  'rank': 1,
                  'user_id': 'u1',
                  'display_name': 'Solo Champ',
                  'score': 50,
                  'quests': 1,
                  'home_town': 'Dagupan City',
                },
              ],
              'entries': <dynamic>[],
              'me': null,
            }),
        pushServiceProvider.overrideWithValue(_FakePush()),
      ],
      child: MaterialApp(
        theme: AppTheme.pixel,
        home: const PlazaScreen(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const ValueKey('plaza_standings_empty')), findsNothing);
    expect(find.byKey(const ValueKey('plaza_podium')), findsOneWidget);
    expect(find.text('Solo Champ'), findsOneWidget);
  });

  testWidgets('#45: CulturalQuizDetailScreen shows real question count & pass mark',
      (tester) async {
    final quiz = CulturalQuizModel.fromJson({
      'id': 'q-3',
      'destination_id': 'spot-1',
      'destination_name': 'Bolinao Lighthouse',
      'municipality': 'Bolinao',
      'gps_lat': 16.3,
      'gps_lng': 119.79,
      'title': 'Lighthouse Lore',
      'description': 'Three quick questions.',
      'language': 'en',
      'radius_meters': 200,
      'xp_reward': 25,
      'time_limit_minutes': 15,
      'cooldown_hours': 24,
      'status': 'published',
      'version': 1,
      'question_count': 3,
      'pass_threshold': 2,
      'is_completed': false,
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [
        culturalQuizDetailProvider('q-3').overrideWith((ref) async => quiz),
      ],
      child: MaterialApp(
        theme: AppTheme.pixel,
        home: const CulturalQuizDetailScreen(quizId: 'q-3'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('3 questions (2/3 to pass)'), findsOneWidget);
    expect(find.textContaining('4/5 to pass'), findsNothing);
  });

  testWidgets('#13: SpotCommunitySection hides Helpful button on own note',
      (tester) async {
    final api = _mockApi({
      'GET /spots/spot-1/comments': {
        'success': true,
        'data': [
          {
            'id': 'note-mine',
            'spot_id': 'spot-1',
            'user_id': 'u-author',
            'author_name': 'Maria Santos',
            'content': 'My own field note.',
            'tag': 'tip',
            'helpful_count': 0,
            'created_at': DateTime.now().toIso8601String(),
          },
          {
            'id': 'note-other',
            'spot_id': 'spot-1',
            'user_id': 'u-other',
            'author_name': 'Juan Explorer',
            'content': 'Someone else wrote this.',
            'tag': 'tip',
            'helpful_count': 2,
            'created_at': DateTime.now().toIso8601String(),
          },
        ],
      },
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(
          (ref) => _FakeAuth(api, ref.read(authRefreshProvider)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.pixel,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: SpotCommunitySection(
              spotId: 'spot-1',
              spotName: 'Test Cove',
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('note_helpful_note-mine')), findsNothing);
    expect(
        find.byKey(const ValueKey('note_helpful_note-other')), findsOneWidget);
  });

  testWidgets('#31: Merchant Add product dialog validates negative price and stays open',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    int postCalls = 0;
    final api = _mockApi(
      {
        'GET /merchant/workspace': {
          'success': true,
          'data': {
            'merchant': {
              'id': 'm1',
              'business_name': 'Bangus Grill',
              'category': 'dining',
              'municipality': 'Dagupan',
              'status': 'approved',
              'published': true,
            },
            'products_count': 0,
            'vouchers_count': 0,
          },
        },
        'GET /merchant/products': {'success': true, 'data': <dynamic>[]},
        'GET /merchant/vouchers': {'success': true, 'data': <dynamic>[]},
        'GET /merchant/funding-summary': {
          'success': true,
          'data': {'balance': 0},
        },
        'GET /merchant/suki-card': {'success': true, 'data': null},
      },
      onRequest: (opt) {
        if (opt.method == 'POST' && opt.path == '/merchant/products') {
          postCalls++;
        }
      },
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(
          (ref) => _FakeAuth(api, ref.read(authRefreshProvider)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.pixel,
        home: const MerchantDashboardScreen(initialTab: 'catalog'),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('+ Add product'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('merchant_product_name')),
      'Grilled Bangus',
    );
    await tester.enterText(
      find.byKey(const ValueKey('merchant_product_price')),
      '-50',
    );
    await tester.tap(find.byKey(const ValueKey('merchant_product_save')));
    await tester.pumpAndSettle();

    // Dialog remains open with inline error and no failed API call
    expect(find.byKey(const ValueKey('merchant_product_error')), findsOneWidget);
    expect(find.text('Price must be 0 or greater.'), findsOneWidget);
    expect(find.byKey(const ValueKey('merchant_product_name')), findsOneWidget);
    expect(postCalls, 0);
  });

  testWidgets('#25: AffiliateApplicationScreen shows server phone validation error',
      (tester) async {
    tester.view.physicalSize = const Size(800, 5000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fakeMap = FakeJdqMap();
    final api = _mockApi({
      'POST /affiliate/applications': Response(
        requestOptions: RequestOptions(path: '/affiliate/applications'),
        statusCode: 400,
        data: {
          'success': false,
          'error': {
            'code': 'VALIDATION_ERROR',
            'message': 'Request schema validation failed.',
            'details': [
              {
                'field': 'contact_phone',
                'issue': 'Phone number must be at least 7 characters',
              },
            ],
          },
        },
      ),
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(
          (ref) => _FakeAuth(api, ref.read(authRefreshProvider)),
        ),
        jdqMapFactoryProvider.overrideWithValue(() => fakeMap),
        mapStyleProvider.overrideWith((ref) async => '{}'),
      ],
      child: MaterialApp(
        theme: AppTheme.pixel,
        home: const AffiliateApplicationScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('affiliate_section_3')));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Dagupan Cafe');
    await tester.enterText(fields.at(1), 'Dagupan City');
    await tester.enterText(fields.at(2), 'Pangasinan');
    await fakeMap.easeTo(const LatLng(16.041, 120.335), 15,
        reducedMotion: true);
    await tester.pump();
    await tester.ensureVisible(
        find.byKey(const ValueKey('affiliate_confirm_location')));
    await tester.tap(find.byKey(const ValueKey('affiliate_confirm_location')));
    await tester.pump();

    await tester.enterText(fields.at(6), '12ab');
    await tester.tap(find.byKey(const ValueKey('affiliate_goal_quest_stop')));
    await tester.tap(find.byKey(const ValueKey('affiliate_section_4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('affiliate_declaration_checkbox')));
    await tester.pump();

    final submitBtn = find.byKey(const ValueKey('affiliate_submit'));
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(
      find.text('Phone number must be at least 7 characters'),
      findsOneWidget,
    );
    expect(find.textContaining('Check your connection'), findsNothing);
  });

  testWidgets('#19: SpotDetailScreen shows Create quest to author when spot has 0 quests',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final api = _mockApi({
      'GET /spots/spot-own/comments': {'success': true, 'data': <dynamic>[]},
      'GET /spots/spot-own/alternatives': {'success': true, 'data': <dynamic>[]},
    });
    final spot = SpotModel(
      id: 'spot-own',
      slug: 'spot-own',
      name: 'My Own Spot',
      description: 'Published spot with zero quests.',
      category: 'nature_outdoors',
      subcategory: 'beach',
      municipality: 'Bolinao',
      address: 'Patar, Bolinao',
      gpsLat: 16.3,
      gpsLng: 119.79,
      imageUrl: '',
      sourceName: 'Maria Santos',
      trustLevel: 'community',
      tags: const [],
      reasons: const [],
      status: 'published',
      createdBy: 'u-author',
    );
    String? pushedRoute;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => SpotDetailScreen(spot: spot),
        ),
        GoRoute(
          path: '/explore/:slug/quests/new',
          builder: (_, state) {
            pushedRoute = state.uri.toString();
            return const Scaffold(body: Text('Quest Builder'));
          },
        ),
      ],
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(
          (ref) => _FakeAuth(api, ref.read(authRefreshProvider)),
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.pixel,
        routerConfig: router,
      ),
    ));
    await tester.pumpAndSettle();

    final createBtn = find.byKey(const ValueKey('spot_create_quest_btn'));
    expect(createBtn, findsOneWidget);
    await tester.tap(createBtn);
    await tester.pumpAndSettle();

    expect(pushedRoute, '/explore/spot-own/quests/new');
  });
}
