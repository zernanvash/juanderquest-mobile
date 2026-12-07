import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/trail_vlog/models/vlog_manifest.dart';
import 'package:juanderquest_app/features/trail_vlog/widgets/pixel_vlog_hud_overlay.dart';

void main() {
  testWidgets(
      'PixelVlogFrameOverlay renders brand tag, GPS route tracker, and lower third for every style',
      (tester) async {
    const sampleRoute = <double>[
      119.86, 16.38,
      119.88, 16.39,
      119.91, 16.36,
      119.95, 16.33,
    ];
    const sampleStops = <double>[
      119.86, 16.38,
      119.91, 16.36,
      119.95, 16.33,
    ];

    for (final style in VlogFrameStyle.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.pixel,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 640,
                child: PixelVlogFrameOverlay(
                  frameStyle: style,
                  badgeText: '2/3',
                  title: 'Cape Bolinao Lighthouse',
                  subtitle: 'Bolinao · 3:45 PM',
                  routeCoords: sampleRoute,
                  stopCoords: sampleStops,
                  currentStep: 2,
                  totalSteps: 3,
                  totalKm: 12.4,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('vlog_hud_edge_frame')), findsOneWidget);
      expect(find.byKey(const ValueKey('vlog_hud_brand_tag')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('vlog_hud_route_tracker')), findsOneWidget);
      expect(find.text('JUANDERQUEST'), findsOneWidget);
      expect(find.text('12.4KM'), findsOneWidget);
      expect(find.text('GPS'), findsOneWidget);
      expect(find.text('JUANDERQUEST.APP'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
      'PixelVlogRouteTracker renders stylized LOG tracker when no GPS polyline exists',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.pixel,
        home: const Scaffold(
          body: Center(
            child: PixelVlogRouteTracker(
              frameStyle: VlogFrameStyle.hiyasGold,
              currentStep: 2,
              totalSteps: 4,
              isCustom: true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('2/4'), findsOneWidget);
    expect(find.text('LOG'), findsOneWidget);
    expect(find.text('N'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OutroStampCard renders JUANDERQUEST brand stamp and mini GPS route',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.pixel,
        home: const Scaffold(
          body: SizedBox(
            width: 360,
            height: 640,
            child: OutroStampCard(
              trailTitle: 'Bolinao Coastal Trail',
              totalStops: 3,
              totalKm: 14.2,
              rewardPoints: 150,
              frameStyle: VlogFrameStyle.bamboo,
              routeCoords: [119.86, 16.38, 119.91, 16.36, 119.95, 16.33],
              stopCoords: [119.86, 16.38, 119.95, 16.33],
            ),
          ),
        ),
      ),
    );

    expect(find.text('TRAIL COMPLETE!'), findsOneWidget);
    expect(find.text('JUANDERQUEST · JUANDERQUEST.APP'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('vlog_hud_route_tracker')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
