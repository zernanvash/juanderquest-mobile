import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/trail_vlog/models/vlog_manifest.dart';
import 'package:juanderquest_app/features/trail_vlog/services/trail_vlog_vault.dart';
import 'package:juanderquest_app/features/trail_vlog/services/vlog_camera_adapter.dart';
import 'package:juanderquest_app/features/trail_vlog/widgets/pixel_vlog_recorder_sheet.dart';

class _FakeCam implements VlogCameraAdapter {
  bool _ready = false;
  int recordCount = 0;

  @override
  bool get isInitialized => _ready;
  @override
  bool get isAudioEnabled => true;
  @override
  bool get isFrontCamera => false;
  @override
  String? get errorMessage => null;

  @override
  Future<void> initialize({
    required bool frontCamera,
    required bool enableAudio,
  }) async =>
      _ready = true;

  @override
  Future<void> startRecording() async => recordCount++;

  @override
  Future<String> stopRecording() async => '/mem/clip_$recordCount.mp4';

  @override
  Widget buildPreview(BuildContext context) =>
      const ColoredBox(color: Colors.black54);

  @override
  Future<void> dispose() async => _ready = false;
}

class _CaptureVault extends TrailVlogVault {
  final List<({int stopPosition, int durationMs, String path})> saved = [];

  @override
  Future<TrailVlogManifest> saveClip({
    required String trailId,
    required String trailTitle,
    required int totalStops,
    required double totalKm,
    int rewardPoints = 0,
    required VlogClipKind kind,
    required int stopPosition,
    String? spotId,
    required String spotName,
    required String municipality,
    required String sourceFilePath,
    int durationMs = 3000,
    String cameraFacing = 'back',
  }) async {
    saved.add((
      stopPosition: stopPosition,
      durationMs: durationMs,
      path: sourceFilePath,
    ));
    return TrailVlogManifest(
      trailId: trailId,
      trailTitle: trailTitle,
      totalStops: totalStops,
      totalKm: totalKm,
      clips: [
        for (final s in saved)
          VlogClipEntry(
            id: '${kind.key}_${s.stopPosition}',
            kind: kind,
            stopPosition: s.stopPosition,
            spotName: spotName,
            municipality: municipality,
            capturedAtIso: '2026-12-07T07:00:00Z',
            filePath: s.path,
            durationMs: s.durationMs,
          ),
      ],
    );
  }
}

Widget _host(_CaptureVault vault, _FakeCam cam) => ProviderScope(
      overrides: [
        trailVlogVaultProvider.overrideWithValue(vault),
        vlogCameraAdapterFactoryProvider.overrideWithValue(() => cam),
      ],
      child: MaterialApp(
        theme: AppTheme.pixel,
        home: const PixelVlogRecorderSheet(
          trailId: 'custom_99',
          trailTitle: 'Bolinao Roadtrip',
          totalStops: 0,
          totalKm: 0,
          kind: VlogClipKind.custom,
          stopPosition: 1,
          spotName: 'Bolinao Roadtrip',
          municipality: 'Custom JuanLog',
          isTrailRunning: false,
        ),
      ),
    );

void main() {
  testWidgets('5S toggle records a 5000ms clip and + NEXT keeps camera open',
      (tester) async {
    final vault = _CaptureVault();
    final cam = _FakeCam();
    await tester.pumpWidget(_host(vault, cam));
    await tester.pump();

    // Switch from default 3S to 5S.
    expect(find.text('REC 3S VLOG'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('vlog_duration_5s')));
    await tester.pump();
    expect(find.text('REC 5S VLOG'), findsOneWidget);

    // Record Clip 1 (5 seconds).
    await tester.tap(find.byKey(const ValueKey('vlog_shutter_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 5100));
    await tester.pump();
    expect(find.textContaining('5.0S CLIP'), findsWidgets);

    // Save Clip 1 and stay in camera for Clip 2 via + NEXT.
    await tester.tap(find.byKey(const ValueKey('vlog_next_clip_button')));
    await tester.pump();
    expect(vault.saved.length, 1);
    expect(vault.saved.first.stopPosition, 1);
    expect(vault.saved.first.durationMs, 5000);
    expect(find.text('1 SAVED'), findsOneWidget);
    expect(find.byKey(const ValueKey('vlog_finish_session')), findsOneWidget);

    // Switch back to 3S and record Clip 2.
    await tester.tap(find.byKey(const ValueKey('vlog_duration_3s')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('vlog_shutter_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3100));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('vlog_use_clip_button')));
    await tester.pump();
    expect(vault.saved.length, 2);
    expect(vault.saved[1].stopPosition, 2);
    expect(vault.saved[1].durationMs, 3000);
  });
}
