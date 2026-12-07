import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/pixel/pixel_item_slot.dart';
import 'package:juanderquest_app/core/pixel/pixel_text_3d.dart';
import 'package:juanderquest_app/features/auth/models/user_model.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/quests/models/quest_model.dart';
import 'package:juanderquest_app/features/quests/screens/quest_detail_screen.dart';

/// Plan 131 C.3: the quest step ledger.
class _Auth extends AuthNotifier {
  _Auth(super.apiClient, super.refreshNotifier, UserModel user) {
    state = AuthState(user: user, token: 'token');
  }

  @override
  Future<void> refreshProfile() async {}
}

final _user = UserModel(
  id: 'u-131',
  seedId: 'seed-131',
  displayName: 'Ledger Tester',
  email: 'ledger@test.local',
  avatarUrl: '',
  role: 'explorer',
  demoPoints: 100,
);

const _steps = [
  QuestStepModel(
    order: 1,
    title: 'Check in at the plaza',
    description: 'Stand near the pin.',
    checkpointType: 'location',
    required: true,
    status: 'verified',
  ),
  QuestStepModel(
    order: 2,
    title: 'Scan the marker',
    description: 'Find the QR marker.',
    checkpointType: 'qr',
    required: true,
    status: 'ready',
  ),
  QuestStepModel(
    order: 3,
    title: 'Snap the view',
    description: 'Take a photo.',
    checkpointType: 'photo',
    required: true,
    status: 'not_started',
  ),
];

QuestModel _quest() => QuestModel(
      id: 'q-131',
      title: 'Ledger Quest',
      description: 'A quest with three steps.',
      category: 'eco',
      locationName: 'Lingayen',
      gpsLat: 16.02,
      gpsLng: 120.23,
      radiusMeters: 100,
      rewardPoints: 50,
      markerImageUrl: '',
      baseRewardPhp: 25,
      difficultyFactor: 1,
      steps: _steps,
      tags: const ['eco'],
    );

ApiClient _client() {
  final client = ApiClient(enableRetries: false);
  client.dio.interceptors.insert(
    0,
    InterceptorsWrapper(onRequest: (options, handler) {
      handler.resolve(Response(
        requestOptions: options,
        statusCode: 200,
        data: {
          'success': true,
          'data': {'has_completed': false, 'active_attempt': null},
        },
      ));
    }),
  );
  return client;
}

Future<void> _pump(WidgetTester tester,
    {Size size = const Size(800, 3000), double textScale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final client = _client();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(client),
      authProvider.overrideWith((ref) =>
          _Auth(client, ref.watch(authRefreshProvider.notifier), _user)),
    ],
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: QuestDetailScreen(quest: _quest()),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('locked step sits in a stone slot with a silhouette and lock',
      (tester) async {
    await _pump(tester);
    final locked = find.byKey(const ValueKey('quest_task_3'));
    expect(locked, findsOneWidget);
    final slot = tester.widget<PixelItemSlot>(
        find.descendant(of: locked, matching: find.byType(PixelItemSlot)));
    expect(slot.filled, isFalse);
    expect(slot.style, PixelItemSlotStyle.stone);
    expect(
        find.descendant(
            of: locked,
            matching: find.byKey(const ValueKey('quest_task_lock_3'))),
        findsOneWidget);
    final silhouettes = tester
        .widgetList<PixelIconFit>(
            find.descendant(of: locked, matching: find.byType(PixelIconFit)))
        .where((icon) => icon.silhouette);
    expect(silhouettes, isNotEmpty);

    // Open steps keep full-colour art in a wood slot, and no step fades.
    final ready = find.byKey(const ValueKey('quest_task_2'));
    final readySlot = tester.widget<PixelItemSlot>(
        find.descendant(of: ready, matching: find.byType(PixelItemSlot)));
    expect(readySlot.filled, isTrue);
    expect(find.descendant(of: locked, matching: find.byType(Opacity)),
        findsNothing);
    // Steps are joined by connectors.
    expect(
        find.byKey(const ValueKey('quest_task_connector_1')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('quest_task_connector_2')), findsOneWidget);
    expect(find.byKey(const ValueKey('quest_task_connector_3')), findsNothing);
  });

  testWidgets('section headers are pixel section titles', (tester) async {
    await _pump(tester);
    expect(find.byType(PixelSectionTitle), findsWidgets);
    expect(find.byKey(const ValueKey('quest_tasks_title')), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(568, 320)]) {
    testWidgets('ledger fits at ${size.width}x${size.height} with 2x text',
        (tester) async {
      await _pump(tester, size: size, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  }
}
