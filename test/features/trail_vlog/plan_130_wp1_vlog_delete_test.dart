// Plan 130 WP-1: creators can delete a whole JuanLog or one clip, always
// after a pixel confirmation dialog, and the MY VLOGS list updates in place.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/dashboard/widgets/home_vlog_panel.dart';
import 'package:juanderquest_app/features/trail_vlog/models/vlog_manifest.dart';
import 'package:juanderquest_app/features/trail_vlog/services/trail_vlog_vault.dart';
import 'package:juanderquest_app/features/trail_vlog/services/vlog_compiler_service.dart';
import 'package:juanderquest_app/features/trail_vlog/widgets/trail_vlog_studio_sheet.dart';

/// In-memory vault: no files, records what was deleted.
class _MemVault extends TrailVlogVault {
  final Map<String, TrailVlogManifest> store = {};
  final List<String> deletedVlogs = [];
  final List<String> deletedClips = [];

  @override
  Future<TrailVlogManifest?> loadManifest(String trailId) async =>
      store[trailId];

  @override
  Future<List<TrailVlogManifest>> listAllVlogs() async => store.values.toList();

  @override
  Future<void> deleteTrailVlog(String trailId) async {
    deletedVlogs.add(trailId);
    store.remove(trailId);
  }

  @override
  Future<TrailVlogManifest?> deleteClip(
    String trailId, {
    required VlogClipKind kind,
    required int stopPosition,
  }) async {
    final m = store[trailId];
    if (m == null) return null;
    deletedClips.add('$trailId:${kind.key}:$stopPosition');
    final next = m.copyWith(
      clips: m.clips
          .where((c) => !(c.kind == kind && c.stopPosition == stopPosition))
          .toList(),
    );
    store[trailId] = next;
    return next;
  }
}

class _NoThumbCompiler extends VlogCompilerService {
  _NoThumbCompiler(TrailVlogVault vault)
      : super(vault: vault, tempDirProvider: () async => Directory.systemTemp);

  @override
  Future<Map<String, String>> extractThumbnails(List<String> clipPaths) async =>
      const {};
}

VlogClipEntry _clip(int pos) => VlogClipEntry(
      id: 'custom_$pos',
      kind: VlogClipKind.custom,
      stopPosition: pos,
      spotName: 'Clip $pos',
      municipality: 'Custom JuanLog',
      capturedAtIso: '2026-12-07T01:00:00Z',
      filePath: '/mem/custom_$pos.mp4',
    );

TrailVlogManifest _custom(String id, int clips) => TrailVlogManifest(
      trailId: id,
      trailTitle: 'Beach day',
      totalStops: 0,
      totalKm: 0,
      isCustom: true,
      clips: [for (var i = 1; i <= clips; i++) _clip(i)],
    );

/// A button that opens the studio the way the app does (root-navigator sheet).
Widget _studioApp(_MemVault vault, TrailVlogManifest manifest) {
  return ProviderScope(
    overrides: [
      trailVlogVaultProvider.overrideWithValue(vault),
      vlogCompilerServiceProvider.overrideWithValue(_NoThumbCompiler(vault)),
    ],
    child: MaterialApp(
      theme: AppTheme.pixel,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              key: const ValueKey('open_studio'),
              onPressed: () => TrailVlogStudioSheet.show(
                context,
                manifest: manifest,
                hasVipFramesOverride: true,
              ),
              child: const Text('OPEN'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  group('TrailVlogStudioSheet delete (Plan 130 WP-1)', () {
    testWidgets('REMOVE THIS CLIP asks first; cancel keeps it, remove drops it',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final vault = _MemVault();
      final m = _custom('custom_1', 2);
      vault.store[m.trailId] = m;

      await tester.pumpWidget(_studioApp(vault, m));
      await tester.tap(find.byKey(const ValueKey('open_studio')));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 CLIPS ·'), findsOneWidget);

      final remove = find.byKey(const ValueKey('vlog_studio_delete_clip'));
      await _tapVisible(tester, remove);
      expect(find.text('REMOVE CLIP?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('vlog_delete_cancel')));
      await tester.pumpAndSettle();
      expect(vault.deletedClips, isEmpty);

      await _tapVisible(tester, remove);
      await tester.tap(find.byKey(const ValueKey('vlog_delete_confirm')));
      await tester.pumpAndSettle();
      expect(vault.deletedClips, ['custom_1:custom:1']);
      expect(find.textContaining('1 CLIP ·'), findsOneWidget);
    });

    testWidgets('removing the last clip deletes the JuanLog and closes',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final vault = _MemVault();
      final m = _custom('custom_2', 1);
      vault.store[m.trailId] = m;

      await tester.pumpWidget(_studioApp(vault, m));
      await tester.tap(find.byKey(const ValueKey('open_studio')));
      await tester.pumpAndSettle();
      await _tapVisible(
          tester, find.byKey(const ValueKey('vlog_studio_delete_clip')));
      expect(find.textContaining('last clip'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('vlog_delete_confirm')));
      await tester.pumpAndSettle();
      expect(vault.deletedVlogs, ['custom_2']);
      expect(find.byKey(const ValueKey('vlog_studio_close')), findsNothing);
    });

    testWidgets('DEL deletes the whole vlog after confirming and closes',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final vault = _MemVault();
      final m = _custom('custom_3', 3);
      vault.store[m.trailId] = m;

      await tester.pumpWidget(_studioApp(vault, m));
      await tester.tap(find.byKey(const ValueKey('open_studio')));
      await tester.pumpAndSettle();
      await _tapVisible(
          tester, find.byKey(const ValueKey('vlog_studio_delete_vlog')));
      expect(find.text('DELETE VLOG?'), findsOneWidget);
      expect(find.textContaining('all 3 clips'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('vlog_delete_confirm')));
      await tester.pumpAndSettle();
      expect(vault.deletedVlogs, ['custom_3']);
      expect(find.byKey(const ValueKey('vlog_studio_close')), findsNothing);
    });
  });

  group('MY VLOGS sheet delete (Plan 130 WP-1)', () {
    testWidgets('delete asks first, updates the list, closes when empty',
        (tester) async {
      final vault = _MemVault();
      vault.store['custom_a'] = _custom('custom_a', 1);
      vault.store['custom_b'] =
          _custom('custom_b', 2).copyWith(trailTitle: 'Market run');

      await tester.pumpWidget(ProviderScope(
        overrides: [trailVlogVaultProvider.overrideWithValue(vault)],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SingleChildScrollView(child: HomeVlogPanel()),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home_vlog_my_vlogs')));
      await tester.pumpAndSettle();
      expect(find.text('CUSTOM · 1 CLIP'), findsOneWidget);
      expect(find.text('CUSTOM · 2 CLIPS'), findsOneWidget);

      // Cancel keeps it.
      await tester.tap(find.byKey(const ValueKey('home_vlog_delete_custom_a')));
      await tester.pumpAndSettle();
      expect(find.text('DELETE VLOG?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('vlog_delete_cancel')));
      await tester.pumpAndSettle();
      expect(vault.deletedVlogs, isEmpty);

      // Confirm removes it and the list updates without reopening.
      await tester.tap(find.byKey(const ValueKey('home_vlog_delete_custom_a')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('vlog_delete_confirm')));
      await tester.pumpAndSettle();
      expect(vault.deletedVlogs, ['custom_a']);
      expect(
          find.byKey(const ValueKey('home_vlog_saved_custom_a')), findsNothing);
      expect(find.byKey(const ValueKey('home_vlog_saved_custom_b')),
          findsOneWidget);

      // Deleting the last one closes the sheet.
      await tester.tap(find.byKey(const ValueKey('home_vlog_delete_custom_b')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('vlog_delete_confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home_vlog_saved_list')), findsNothing);
    });
  });
}
