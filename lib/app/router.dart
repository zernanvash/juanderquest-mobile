import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/app_theme.dart';
import '../features/app_update/widgets/startup_update_gate.dart';
import '../features/auth/providers/auth_provider.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/qr/screens/quick_qr_screen.dart';
import '../features/wallet/screens/transactions_screen.dart';
import '../features/wallet/screens/wallet_connect_screen.dart';
import '../features/quests/models/quest_model.dart';
import '../features/quests/screens/quest_detail_screen.dart';
import '../features/quests/screens/quest_funding_screen.dart';
import '../features/ar_experience/screens/ar_diagnostics_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/spots/screens/interests_screen.dart';
import '../features/ar_experience/screens/ar_quest_screen.dart';
import '../features/ar_experience/screens/arcade_screen.dart';
import '../features/submissions/screens/submission_history_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/profile/screens/badges_screen.dart';
import '../features/profile/screens/affiliate_application_screen.dart';
import '../features/notifications/screens/notifications_screen.dart';
import '../features/settings/screens/settings_screen.dart';
import '../features/settings/screens/change_email_screen.dart';
import '../features/settings/screens/settings_notifications_screen.dart';
import '../features/settings/screens/settings_updates_screen.dart';
import '../features/settings/screens/settings_developer_screen.dart';
import '../features/pixel_lab/v03/pixel_lab_v03_screen.dart';
import '../features/pixel_lab/pixel_lab_screen.dart';
import '../features/cosmetics/screens/appearance_screen.dart';
import '../features/map/screens/map_view_screen.dart';
import '../features/merchant/screens/affiliate_pending_screen.dart';
import '../features/merchant/screens/merchant_dashboard_screen.dart';
import '../features/merchant/screens/merchant_page_screen.dart';
import '../features/merchant/screens/merchant_vouchers_screen.dart';
import '../features/merchant/screens/merchant_staff_screen.dart';
import '../features/merchant/screens/merchant_counter_history_screen.dart';
import '../features/merchant/screens/merchant_analytics_screen.dart';
import '../features/merchant/screens/merchant_location_screen.dart';
import '../features/merchant/screens/merchant_directory_screen.dart';
import '../features/merchant/suki/suki_standee_screen.dart';
import '../features/vote/screens/vote_screen.dart';
import '../features/vote/screens/proposal_list_screen.dart';
import '../features/juanchoice/screens/juanchoice_screen.dart';
import '../features/shop/screens/shop_screen.dart';
import '../features/cultural_quizzes/screens/nearby_quizzes_screen.dart';
import '../features/spots/screens/spot_explore_screen.dart';
import '../features/spots/screens/spot_search_screen.dart';
import '../features/spots/screens/spot_detail_screen.dart';
import '../features/spots/screens/spot_edit_screen.dart';
import '../features/spots/screens/spot_discovery_studio_screen.dart';
import '../features/spots/utils/spot_location_handoff.dart';
import '../features/spots/utils/spot_posting.dart';
import '../features/spots/screens/saved_spots_screen.dart';
import '../features/suki/screens/suki_card_screen.dart';
import '../features/suki/screens/suki_cards_screen.dart';
import '../features/suki/screens/suki_points_history_screen.dart';
import '../features/quests/screens/quest_list_screen.dart';
import '../features/quests/screens/campaign_detail_screen.dart';
import '../features/quests/models/campaign_model.dart';
import '../features/spots/models/spot_model.dart';
import '../features/quests/screens/quest_builder_screen.dart';
import '../features/quests/screens/qr_sheet_screen.dart';
import '../features/recap/recap_screen.dart';
import '../features/quests/screens/my_quests_screen.dart';
import '../features/plaza/people_screen.dart';
import '../features/plaza/plaza_screen.dart';
import '../features/about/screens/about_screen.dart';
import '../features/trail/trail_catalog_screen.dart';
import '../features/dashboard/screens/almanac_screen.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/navigation/models/route_model.dart';
import '../features/navigation/screens/navigation_screen.dart';
import '../features/cultural_quizzes/models/cultural_quiz_model.dart';
import '../features/cultural_quizzes/screens/cultural_quiz_detail_screen.dart';
import '../features/cultural_quizzes/screens/cultural_quiz_play_screen.dart';
import '../features/cultural_quizzes/screens/cultural_quiz_result_screen.dart';
import '../features/ar_experience/games/laro_board.dart';
import 'main_shell.dart';
import 'auth_redirect.dart';
import '../core/config/distribution.dart';
import '../features/safety/blocked_users_screen.dart';

CustomTransitionPage buildDirectionalSlidePage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      const begin = Offset(1.0, 0.0);
      const end = Offset.zero;
      final curve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final tween = Tween(
        begin: begin,
        end: end,
      ).chain(CurveTween(curve: Curves.easeOutCubic));

      return SlideTransition(
        position: animation.drive(tween),
        child: FadeTransition(opacity: curve, child: child),
      );
    },
  );
}

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  // GoRouter listens to auth changes itself. Watching the notifier here also
  // rebuilds the router during a redirect, leaving the old callback with a
  // stale Riverpod ref when sign-in triggers notifyListeners().
  final refreshNotifier = ref.read(authRefreshProvider);

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      if (authState.isRestoringSession) {
        if (state.matchedLocation == '/') return null;
        return '/?redirect=${Uri.encodeComponent(state.uri.toString())}';
      }
      final loggedIn = authState.isAuthenticated;
      return resolveAuthRedirect(
        loggedIn: loggedIn,
        matchedLocation: state.matchedLocation,
        uri: state.uri,
      );
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Consumer(
          builder: (context, ref, _) =>
              ref.watch(authProvider).isRestoringSession
                  ? const _RestoringSessionScreen()
                  : const LoginScreen(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => MainShell(
          navigationShell: navigationShell,
          location: state.uri.path,
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (context, state) => const DashboardScreen(),
              ),
              // Plan 70: posting lives in the Spot Discovery Studio (query kept).
              GoRoute(
                path: '/spots/new',
                redirect: (context, state) => Uri(
                  path: '/map/add-spot',
                  queryParameters: state.uri.queryParameters.isEmpty
                      ? null
                      : state.uri.queryParameters,
                ).toString(),
              ),
              // Full-screen pages that open spots or quests live in this branch: go_router 14
              // asserts (duplicate page key) when a root-navigator page pushes a shell route.
              GoRoute(
                path: '/search',
                pageBuilder: (context, state) {
                  final extra = state.extra as Map<String, dynamic>?;
                  return buildDirectionalSlidePage(
                    context: context,
                    state: state,
                    child: SpotSearchScreen(
                      initialQuery: state.uri.queryParameters['q'] ??
                          extra?['q']?.toString(),
                      initialCategory: state.uri.queryParameters['category'] ??
                          extra?['category']?.toString(),
                      initialCrowd: state.uri.queryParameters['crowd'] ??
                          extra?['crowd']?.toString(),
                    ),
                  );
                },
              ),
              GoRoute(
                path: '/notifications',
                pageBuilder: (context, state) => buildDirectionalSlidePage(
                  context: context,
                  state: state,
                  child: const NotificationsScreen(),
                ),
              ),
              GoRoute(
                path: '/saved',
                builder: (context, state) => const SavedSpotsScreen(),
              ),
              // Plan 107: Suki Cards (merchant loyalty), customer side.
              GoRoute(
                path: '/suki',
                builder: (context, state) => SukiCardsScreen(
                  autoScan: state.uri.queryParameters['scan'] == '1',
                ),
                routes: [
                  GoRoute(
                    path: ':programId',
                    builder: (context, state) => SukiCardScreen(
                      programId: state.pathParameters['programId']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'points',
                        builder: (context, state) => SukiPointsHistoryScreen(
                          programId: state.pathParameters['programId']!,
                          cardId: state.uri.queryParameters['cardId'],
                          shopName: state.uri.queryParameters['title'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              // Owner 2026-11-16: the Almanac opens from the main menu.
              GoRoute(
                path: '/almanac',
                builder: (context, state) => const AlmanacScreen(),
              ),
              GoRoute(
                path: '/arcade',
                builder: (context, state) => const ArcadeScreen(),
              ),
              GoRoute(
                path: '/quests',
                builder: (context, state) => const QuestListScreen(),
                routes: [
                  GoRoute(
                    path: 'campaigns/:id',
                    pageBuilder: (context, state) => buildDirectionalSlidePage(
                      context: context,
                      state: state,
                      child: CampaignDetailScreen(
                        campaignId: state.pathParameters['id'] ?? '',
                        initialCampaign: state.extra as CampaignModel?,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => QuestDetailScreen(
                      questId: state.pathParameters['id'] ?? '',
                    ),
                    routes: [
                      GoRoute(
                        path: 'funding',
                        builder: (context, state) => QuestFundingScreen(
                          questId: state.pathParameters['id'] ?? '',
                        ),
                      ),
                      GoRoute(
                        path: 'ar',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => ArQuestScreen(
                          questId: state.pathParameters['id'] ?? '',
                          stepOrder: int.tryParse(
                            state.uri.queryParameters['step'] ?? '',
                          ),
                          quest: state.extra is QuestModel
                              ? state.extra as QuestModel
                              : null,
                        ),
                      ),
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => QuestBuilderScreen(
                          questId: state.pathParameters['id'] ?? '',
                        ),
                      ),
                      GoRoute(
                        path: 'qr-sheet',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => QrSheetScreen(
                          questId: state.pathParameters['id'] ?? '',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: '/choice',
                builder: (context, state) => const JuanChoiceScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => JuanChoiceDetailScreen(
                      campaignId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'candidates/:candidateId',
                        builder: (context, state) => JuanChoiceDetailScreen(
                          campaignId: state.pathParameters['id']!,
                          focusCandidateId: state.pathParameters['candidateId'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore',
                builder: (context, state) => const SpotExploreScreen(),
                routes: [
                  GoRoute(
                    path: ':slug',
                    builder: (context, state) => SpotDetailRouteScreen(
                      slug: state.pathParameters['slug']!,
                      initialSpot: state.extra is SpotModel
                          ? state.extra as SpotModel
                          : null,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) {
                          final extra = state.extra;
                          if (extra is SpotModel) {
                            return SpotEditScreen(spot: extra);
                          }
                          return SpotDetailRouteScreen(
                            slug: state.pathParameters['slug']!,
                          );
                        },
                      ),
                      GoRoute(
                        path: 'quests/new',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => QuestBuilderScreen(
                          spotSlug: state.pathParameters['slug'],
                          initialSpot: state.extra is SpotModel
                              ? state.extra as SpotModel
                              : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/map',
                builder: (context, state) => const MapViewScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/shop',
                builder: (context, state) => const ShopScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) =>
                    ProfileScreen(initialTab: state.uri.queryParameters['tab']),
                routes: [
                  GoRoute(
                    path: 'badges',
                    pageBuilder: (context, state) => buildDirectionalSlidePage(
                      context: context,
                      state: state,
                      child: const BadgesScreen(),
                    ),
                  ),
                  // Plan 131 B.1: Edit Profile = the Dressing Room on INFO.
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) =>
                        const AppearanceScreen(initialTab: 0),
                  ),
                  GoRoute(
                    path: ':username',
                    builder: (context, state) => ProfileScreen(
                      username: state.pathParameters['username'],
                      initialTab: state.uri.queryParameters['tab'],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/vote',
        builder: (context, state) => const VoteScreen(),
        routes: [
          GoRoute(
            path: 'proposals',
            builder: (context, state) => const ProposalListScreen(),
          ),
        ],
      ),
      // Plan 67: link a wallet when a purchase needs one.
      GoRoute(
        path: '/wallet/connect',
        builder: (context, state) => const WalletConnectScreen(),
      ),
      GoRoute(
        path: '/affiliate',
        builder: (context, state) => AffiliateApplicationScreen(
          edit: state.uri.queryParameters['edit'] == '1',
        ),
      ),
      // Plan 95: application status and the approved merchant workspace.
      GoRoute(
        path: '/affiliate/pending',
        builder: (context, state) => const AffiliatePendingScreen(),
      ),
      GoRoute(
        path: '/merchant',
        builder: (context, state) => MerchantDashboardScreen(
          initialTab: state.uri.queryParameters['tab'] ?? 'overview',
        ),
      ),
      // Plan 110b: Merchant workspace bridges (vouchers CRUD, staff, history, analytics) & public directory.
      GoRoute(
        path: '/merchant/vouchers',
        builder: (context, state) => const MerchantVouchersScreen(),
      ),
      GoRoute(
        path: '/merchant/staff',
        builder: (context, state) => const MerchantStaffScreen(),
      ),
      GoRoute(
        path: '/merchant/counter-history',
        builder: (context, state) => const MerchantCounterHistoryScreen(),
      ),
      GoRoute(
        path: '/merchant/analytics',
        builder: (context, state) => const MerchantAnalyticsScreen(),
      ),
      GoRoute(
        path: '/merchant/location',
        builder: (context, state) => const MerchantLocationScreen(),
      ),
      GoRoute(
        path: '/merchants',
        builder: (context, state) => const MerchantDirectoryScreen(),
      ),
      // v0.3.10: a shop's public page (in-app links use openMerchantPage).
      GoRoute(
        path: '/merchants/:id',
        builder: (context, state) =>
            MerchantPageScreen(merchantId: state.pathParameters['id']!),
      ),
      // Plan 107: the Suki Card counter standee to print.
      GoRoute(
        path: '/merchant/suki/standee',
        builder: (context, state) => const SukiStandeeScreen(),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: const SettingsScreen(),
        ),
        routes: [
          GoRoute(
            path: 'appearance',
            // `?tab=info` opens INFO (Settings > Edit profile; beta #11).
            builder: (context, state) => AppearanceScreen(
              initialTab: state.uri.queryParameters['tab'] == 'info' ? 0 : 1,
            ),
          ),
          GoRoute(
            path: 'change-email',
            builder: (context, state) => const ChangeEmailScreen(),
          ),
          GoRoute(
            path: 'notifications',
            builder: (context, state) => const SettingsNotificationsScreen(),
          ),
          GoRoute(
            path: 'updates',
            builder: (context, state) => const SettingsUpdatesScreen(),
          ),
          GoRoute(
            path: 'blocked',
            builder: (context, state) => const BlockedUsersScreen(),
          ),
          // Plan 133 WP-3: developer tools and labs are not in the Play build.
          if (kDevToolsEnabled) ...[
            GoRoute(
              path: 'developer',
              builder: (context, state) => const SettingsDeveloperScreen(),
            ),
            GoRoute(
              path: 'pixel-lab',
              builder: (context, state) => const PixelLabScreen(),
            ),
            // Plan 101: v0.3 UI preview.
            GoRoute(
              path: 'pixel-lab-v03',
              builder: (context, state) => const PixelLabV03Screen(),
            ),
          ],
        ],
      ),
      GoRoute(
        path: '/history',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: const SubmissionHistoryScreen(),
        ),
      ),
      GoRoute(
        path: '/trail',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: const TrailCatalogScreen(),
        ),
      ),
      // Plan 56: the author's own quests (drafts included).
      GoRoute(
        path: '/my-quests',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: const MyQuestsScreen(),
        ),
      ),
      // Plan 62 Juander Recap.
      GoRoute(
        path: '/recap',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: const RecapScreen(),
        ),
      ),
      GoRoute(
        path: '/qr',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: QuickQrScreen(
            initialTab: state.uri.queryParameters['tab'] ?? 'scan',
          ),
        ),
      ),
      GoRoute(
        path: '/transactions',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: TransactionsScreen(
            initialTab: state.uri.queryParameters['tab'] ?? 'transactions',
          ),
        ),
      ),
      GoRoute(
        path: '/wallet',
        redirect: (context, state) => '/transactions',
      ),
      GoRoute(
        path: '/blockchain',
        redirect: (context, state) => '/transactions?tab=blockchain',
      ),
      GoRoute(
        path: '/plaza',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: PlazaScreen(
            initialActivityId: state.uri.queryParameters['activity'],
            initialOpenComments: state.uri.queryParameters['comments'] == '1',
          ),
        ),
        routes: [
          GoRoute(
            path: 'people',
            builder: (context, state) => PeopleScreen(
              initialTab:
                  int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0,
            ),
          ),
        ],
      ),
      GoRoute(path: '/leaderboard', redirect: (context, state) => '/plaza'),
      // Plan 77: the AR mini-game ("Laro ng Lahi") weekly boards.
      GoRoute(
        path: '/laro',
        builder: (context, state) => LaroBoardScreen(
          initialGame: state.uri.queryParameters['game'] ?? 'tumbang_preso',
        ),
      ),
      GoRoute(
        path: '/about',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: const AboutScreen(),
        ),
      ),
      // Plan 70: full-screen Spot Discovery Studio; returns the published SpotModel.
      GoRoute(
        path: '/map/add-spot',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final query = state.uri.queryParameters;
          return SpotDiscoveryStudioScreen(
            routePin: StudioPin.tryParse(
              query['lat'],
              query['lng'],
              query['zoom'],
            ),
            routeRecognition: state.extra is SpotRecognitionResult
                ? state.extra as SpotRecognitionResult
                : null,
          );
        },
      ),
      GoRoute(
        path: '/navigate',
        pageBuilder: (context, state) {
          final extra = state.extra;
          NavTarget destination;
          if (extra is NavTarget) {
            destination = extra;
          } else {
            final lat =
                double.tryParse(state.uri.queryParameters['lat'] ?? '') ??
                    16.2045;
            final lng =
                double.tryParse(state.uri.queryParameters['lng'] ?? '') ??
                    120.0435;
            final name = state.uri.queryParameters['name'] ?? 'Hundred Islands';
            final address = state.uri.queryParameters['address'] ?? name;
            destination = NavTarget(
              name: name,
              lat: lat,
              lng: lng,
              address: address,
            );
          }

          final trailId = state.uri.queryParameters['trail_id'];
          final from = state.uri.queryParameters['from'];

          return buildDirectionalSlidePage(
            context: context,
            state: state,
            child: NavigationScreen(
              destination: destination,
              initialTrailId: trailId,
              initialFrom: from,
            ),
          );
        },
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => ForgotPasswordScreen(
          initialEmail: state.uri.queryParameters['email'],
        ),
      ),
      GoRoute(
        path: '/onboarding/interests',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const InterestsScreen(),
      ),
      if (kDevToolsEnabled)
        GoRoute(
          path: '/ar-diagnostics',
          pageBuilder: (context, state) => buildDirectionalSlidePage(
            context: context,
            state: state,
            child: const ArDiagnosticsScreen(),
          ),
        ),
      GoRoute(
        path: '/cultural-quizzes',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: const NearbyQuizzesScreen(),
        ),
      ),
      GoRoute(
        path: '/cultural-quizzes/:id',
        pageBuilder: (context, state) => buildDirectionalSlidePage(
          context: context,
          state: state,
          child: CulturalQuizDetailScreen(
            quizId: state.pathParameters['id'] ?? '',
          ),
        ),
        routes: [
          GoRoute(
            path: 'play',
            pageBuilder: (context, state) => buildDirectionalSlidePage(
              context: context,
              state: state,
              child: CulturalQuizPlayScreen(
                quizId: state.pathParameters['id'] ?? '',
                session: state.extra as ({
                  CulturalQuizAttemptModel attempt,
                  List<CulturalQuizQuestionModel> questions,
                }),
              ),
            ),
          ),
          GoRoute(
            path: 'result',
            pageBuilder: (context, state) => buildDirectionalSlidePage(
              context: context,
              state: state,
              child: CulturalQuizResultScreen(
                result: state.extra as CulturalQuizGradedResultModel,
              ),
            ),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _RestoringSessionScreen extends StatelessWidget {
  const _RestoringSessionScreen();

  /// The same splash as the startup screen; only the message changes.
  @override
  Widget build(BuildContext context) => Theme(
        data: AppTheme.pixel,
        child: const JdqSplash(message: 'Restoring your account…'),
      );
}

/// Resolves a shared/deep-linked destination without requiring navigation extra.
class SpotDetailRouteScreen extends ConsumerStatefulWidget {
  final String slug;
  final SpotModel? initialSpot;

  const SpotDetailRouteScreen({
    super.key,
    required this.slug,
    this.initialSpot,
  });

  @override
  ConsumerState<SpotDetailRouteScreen> createState() =>
      _SpotDetailRouteScreenState();
}

class _SpotDetailRouteScreenState extends ConsumerState<SpotDetailRouteScreen> {
  late Future<SpotModel> _spotFuture;

  @override
  void initState() {
    super.initState();
    _spotFuture = _fetchSpot();
  }

  Future<SpotModel> _fetchSpot() async {
    final initial = widget.initialSpot;
    if (initial != null) {
      // Owner 2026-11-18: list cards carry no attached photos, so the page
      // shows the card at once and swaps in the full record when it loads.
      _loadFull();
      return initial;
    }
    return _loadFullRecord();
  }

  Future<void> _loadFull() async {
    try {
      final full = await _loadFullRecord();
      if (!mounted) return;
      setState(() {
        _spotFuture = Future.value(full);
      });
    } catch (_) {
      // Keep the card's copy; the page still works without the extra photos.
    }
  }

  Future<SpotModel> _loadFullRecord() async {
    final response = await ref
        .read(apiClientProvider)
        .dio
        .get('/spots/${Uri.encodeComponent(widget.slug)}');
    return SpotModel.fromJson(
      Map<String, dynamic>.from(response.data['data'] as Map),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SpotModel>(
        future: _spotFuture,
        builder: (context, snapshot) {
          if (snapshot.hasData) return SpotDetailScreen(spot: snapshot.data!);
          final error = snapshot.error;
          final missing =
              error is DioException && error.response?.statusCode == 404;
          return Scaffold(
            appBar: AppBar(title: const Text('Destination')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: snapshot.hasError
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            missing
                                ? 'Destination not found.'
                                : 'Destination unavailable. Check your connection.',
                            textAlign: TextAlign.center,
                          ),
                          if (!missing)
                            TextButton(
                              onPressed: () => setState(() {
                                _spotFuture = _fetchSpot();
                              }),
                              child: const Text('Retry'),
                            ),
                        ],
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
          );
        },
      );
}
