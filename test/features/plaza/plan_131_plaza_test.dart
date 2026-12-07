import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/pixel/pixel_feedback.dart';
import 'package:juanderquest_app/core/services/push_service.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/cosmetics/widgets/cosmetic_avatar.dart';
import 'package:juanderquest_app/features/plaza/plaza_models.dart';
import 'package:juanderquest_app/features/plaza/plaza_provider.dart';
import 'package:juanderquest_app/features/plaza/plaza_screen.dart';

/// Plan 131 C.2 / A.3.4: Plaza standings podium and empty state.
class _Feed extends PlazaFeedNotifier {
  _Feed() : super(ApiClient()) {
    state = const AsyncValue.data([]);
  }

  @override
  Future<void> loadFeed({bool reset = false, bool quiet = false}) async {}

  @override
  void setScope(String newScope) {}
}

class _Push extends PushService {
  _Push() : super(ApiClient());

  @override
  Future<bool> hasAskedPermission() async => true;
}

Map<String, dynamic> _entry(int rank, String name, int score) => {
      'rank': rank,
      'user_id': 'u$rank',
      'display_name': name,
      'score': score,
      'quests': rank,
      'home_town': 'Dagupan City',
    };

Future<void> _pump(
  WidgetTester tester,
  Map<String, dynamic> standings, {
  Size size = const Size(800, 3000),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      plazaFeedProvider.overrideWith((ref) => _Feed()),
      plazaStandingsProvider.overrideWith((ref, arg) async => standings),
      pushServiceProvider.overrideWithValue(_Push()),
    ],
    child: MaterialApp(
      theme: AppTheme.pixel,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const PlazaScreen(),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('empty standings show a PixelEmptyState, not a blank box',
      (tester) async {
    await _pump(tester, {'entries': <dynamic>[], 'me': null});
    expect(find.byKey(const ValueKey('plaza_standings_empty')), findsOneWidget);
    expect(find.text('No standings yet'), findsOneWidget);
    expect(find.byKey(const ValueKey('plaza_podium')), findsNothing);
  });

  testWidgets('top three stand on a podium with avatars; rank 4 is a row',
      (tester) async {
    await _pump(tester, {
      'entries': [
        _entry(1, 'Gold Ana', 900),
        _entry(2, 'Silver Ben', 800),
        _entry(3, 'Bronze Cy', 700),
        _entry(4, 'Fourth Di', 600),
      ],
      'me': null,
    });
    final podium = find.byKey(const ValueKey('plaza_podium'));
    expect(podium, findsOneWidget);
    for (final rank in const [1, 2, 3]) {
      expect(
          find.descendant(
              of: podium,
              matching: find.byKey(ValueKey('plaza_standing_$rank'))),
          findsOneWidget);
    }
    expect(find.descendant(of: podium, matching: find.byType(CosmeticAvatar)),
        findsNWidgets(3));
    // Second place stands left of first place, third to the right.
    final x1 =
        tester.getCenter(find.byKey(const ValueKey('plaza_standing_1'))).dx;
    final x2 =
        tester.getCenter(find.byKey(const ValueKey('plaza_standing_2'))).dx;
    final x3 =
        tester.getCenter(find.byKey(const ValueKey('plaza_standing_3'))).dx;
    expect(x2, lessThan(x1));
    expect(x3, greaterThan(x1));
    // First place has the tallest step.
    expect(
        tester
            .getSize(find.byKey(const ValueKey('plaza_podium_step_1')))
            .height,
        greaterThan(tester
            .getSize(find.byKey(const ValueKey('plaza_podium_step_3')))
            .height));
    final row4 = find.byKey(const ValueKey('plaza_standing_4'));
    expect(find.descendant(of: podium, matching: row4), findsNothing);
    expect(find.descendant(of: row4, matching: find.byType(CosmeticAvatar)),
        findsOneWidget);
    expect(find.byType(PixelEmptyState), findsWidgets); // empty feed only
    expect(find.byKey(const ValueKey('plaza_standings_empty')), findsNothing);
  });

  for (final size in const [Size(320, 568), Size(568, 320)]) {
    testWidgets(
        'podium and switches fit at ${size.width}x${size.height} with 2x text',
        (tester) async {
      await _pump(
        tester,
        {
          'entries': [
            _entry(1, 'A very long explorer name', 12345),
            _entry(2, 'Silver Ben', 800),
            _entry(3, 'Bronze Cy', 700),
            _entry(4, 'Fourth Di', 600),
          ],
          'me': _entry(4, 'Fourth Di', 600),
        },
        size: size,
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Friends'), findsOneWidget);
    });
  }

  testWidgets('people actions sit side by side above the switches',
      (tester) async {
    await _pump(tester, {'entries': <dynamic>[], 'me': null});
    final laro =
        tester.getRect(find.byKey(const ValueKey('plaza_laro_boards')));
    final people =
        tester.getRect(find.byKey(const ValueKey('plaza_find_people')));
    expect(laro.top, people.top);
    expect(
        laro.bottom,
        lessThanOrEqualTo(tester
            .getRect(find.byKey(const ValueKey('plaza_scope_segmented')))
            .top));
    expect(StandingEntryModel.fromJson(_entry(1, 'x', 1)).rank, 1);
  });
}
