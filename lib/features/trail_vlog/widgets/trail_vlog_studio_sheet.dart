import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_input.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../shop/providers/cosmetics_provider.dart';
import '../../trail/models/trail_models.dart';
import '../models/vlog_manifest.dart';
import '../services/trail_vlog_vault.dart';
import '../services/vlog_compiler_service.dart';
import 'pixel_vlog_hud_overlay.dart';
import 'pixel_vlog_recorder_sheet.dart';
import 'vlog_clip_player.dart';
import 'vlog_delete_confirm.dart';

/// Provider resolving whether the signed-in traveler unlocked premium Trail Vlog
/// HUD frames via Shop cosmetics or VIP status.
final hasVipVlogFramesProvider = Provider<bool>((ref) {
  final cosmetics = ref.watch(cosmeticsProvider);
  final user = ref.watch(authProvider).user;
  if (cosmetics.owned.isNotEmpty) return true;
  if (user?.cosmetics != null && user!.cosmetics!.isNotEmpty) return true;
  return false;
});

/// Instant sequential preview studio + cosmetic HUD/audio picker + hardware MP4
/// export & social sharing modal for a Trail Vlog.
class TrailVlogStudioSheet extends ConsumerStatefulWidget {
  final TrailVlogManifest manifest;
  final List<TrailStop> stops;
  final List<double> routeCoords;
  final bool? hasVipFramesOverride;

  const TrailVlogStudioSheet({
    super.key,
    required this.manifest,
    this.stops = const [],
    this.routeCoords = const [],
    this.hasVipFramesOverride,
  });

  static Future<void> show(
    BuildContext context, {
    required TrailVlogManifest manifest,
    List<TrailStop> stops = const [],
    List<double> routeCoords = const [],
    bool? hasVipFramesOverride,
  }) {
    // Plan 130 WP-1: root navigator, so the bottom nav bar never covers
    // SAVE MP4 / SHARE VLOG.
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TrailVlogStudioSheet(
        manifest: manifest,
        stops: stops,
        routeCoords: routeCoords,
        hasVipFramesOverride: hasVipFramesOverride,
      ),
    );
  }

  @override
  ConsumerState<TrailVlogStudioSheet> createState() =>
      _TrailVlogStudioSheetState();
}

class _TrailVlogStudioSheetState extends ConsumerState<TrailVlogStudioSheet> {
  late TrailVlogManifest _manifest;
  late List<VlogCompileSegment> _segments;
  int _activeIndex = 0;
  bool _isPlaying = true;
  bool _isCompiling = false;
  String? _statusMessage;
  Timer? _stepTimer;
  AudioPlayer? _bgmPlayer;
  Map<String, String> _thumbs = const {};

  static final bool _inTest =
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    _manifest = widget.manifest;
    _rebuildSegments();
    unawaited(_loadThumbnails());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPlaybackTimers();
    _syncAudio();
  }

  void _rebuildSegments() {
    _segments = VlogCompilerService.buildSegments(
      _manifest,
      stops: widget.stops,
      routeCoords: widget.routeCoords,
    );
    if (_activeIndex >= _segments.length) {
      _activeIndex = 0;
    }
  }

  Future<void> _loadThumbnails() async {
    final paths = _manifest.clips.map((c) => c.filePath).toList();
    if (paths.isEmpty) return;
    final thumbs =
        await ref.read(vlogCompilerServiceProvider).extractThumbnails(paths);
    if (mounted && thumbs.isNotEmpty) {
      setState(() => _thumbs = thumbs);
    }
  }

  void _advanceSegment() {
    if (!mounted || !_isPlaying || _segments.length <= 1) return;
    setState(() {
      _activeIndex = (_activeIndex + 1) % _segments.length;
    });
    _syncPlaybackTimers();
  }

  void _syncPlaybackTimers() {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce || !_isPlaying || _segments.length <= 1) {
      _stepTimer?.cancel();
      _stepTimer = null;
      return;
    }
    _stepTimer?.cancel();
    final activeSeg = _segments[_activeIndex];
    final hasRealVideo = !_inTest &&
        activeSeg.type == 'video' &&
        activeSeg.path.isNotEmpty &&
        File(activeSeg.path).existsSync();
    // Real video segments advance via VlogClipPlayer.onCompleted; keep a safety
    // timer in case a codec stalls, and use exact segment duration for cards.
    final waitMs = hasRealVideo
        ? activeSeg.durationMs.clamp(1500, 6000) + 1500
        : activeSeg.durationMs.clamp(800, 5500);
    _stepTimer = Timer(Duration(milliseconds: waitMs), _advanceSegment);
  }

  Future<void> _syncAudio() async {
    if (_inTest) return;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final wantBgm =
        !reduce && _isPlaying && _manifest.audioMode != VlogAudioMode.original;
    try {
      if (wantBgm) {
        final player = _bgmPlayer ??= AudioPlayer();
        await player.setReleaseMode(ReleaseMode.loop);
        await player.setVolume(0.35);
        await player.play(AssetSource('audio/music/jdq_bgm.mp3'));
      } else if (_bgmPlayer != null) {
        await _bgmPlayer!.pause();
      }
    } catch (_) {}
  }

  Future<void> _selectFrameStyle(
    VlogFrameStyle style,
    bool hasVipFrames,
  ) async {
    if (style.isPremium && !hasVipFrames) {
      showPixelToast(context, 'Unlock in Shop or Juander Pass');
      return;
    }
    final updated = await ref.read(trailVlogVaultProvider).updatePreferences(
          _manifest.trailId,
          frameStyle: style,
        );
    if (!mounted) return;
    setState(() {
      _manifest = updated ?? _manifest.copyWith(frameStyle: style);
      _rebuildSegments();
      _statusMessage = null;
    });
    ref.read(trailVlogRevisionProvider.notifier).state++;
  }

  Future<void> _selectAudioMode(VlogAudioMode mode) async {
    final updated = await ref.read(trailVlogVaultProvider).updatePreferences(
          _manifest.trailId,
          audioMode: mode,
        );
    if (!mounted) return;
    setState(() {
      _manifest = updated ?? _manifest.copyWith(audioMode: mode);
      _statusMessage = null;
    });
    ref.read(trailVlogRevisionProvider.notifier).state++;
    unawaited(_syncAudio());
  }

  Future<String?> _ensureCompiled() async {
    final existing = _manifest.compiledPath;
    if (existing != null && File(existing).existsSync()) {
      return existing;
    }
    setState(() {
      _isCompiling = true;
      _statusMessage = null;
    });
    try {
      final result =
          await ref.read(vlogCompilerServiceProvider).compileTrailVlog(
                context: context,
                manifest: _manifest,
                stops: widget.stops,
                routeCoords: widget.routeCoords,
              );
      final refreshed = await ref
          .read(trailVlogVaultProvider)
          .loadManifest(_manifest.trailId);
      if (mounted) {
        setState(() {
          _manifest = refreshed ??
              _manifest.copyWith(
                compiledPath: () => result.outputPath,
                compiledSizeBytes: () => result.sizeBytes,
              );
        });
        ref.read(trailVlogRevisionProvider.notifier).state++;
      }
      return result.outputPath;
    } catch (e) {
      if (mounted) {
        setState(() => _statusMessage = 'Could not compile MP4. Try again.');
      }
      return null;
    } finally {
      if (mounted) setState(() => _isCompiling = false);
    }
  }

  Future<void> _saveToGallery() async {
    if (_isCompiling) return;
    final path = await _ensureCompiled();
    if (path == null || !mounted) return;
    setState(() => _isCompiling = true);
    try {
      await ref
          .read(vlogCompilerServiceProvider)
          .saveToGallery(path, _manifest.trailTitle);
      if (mounted) {
        setState(() {
          _statusMessage = 'Saved to Gallery (Movies/JuanDerQuest)';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _statusMessage = 'Could not save to Gallery.');
      }
    } finally {
      if (mounted) setState(() => _isCompiling = false);
    }
  }

  /// Plan 124d: records one more 3-second clip into a custom JuanLog.
  Future<void> _addCustomClip() async {
    if (_isCompiling) return;
    final saved = await PixelVlogRecorderSheet.show(
      context,
      trailId: _manifest.trailId,
      trailTitle: _manifest.trailTitle,
      totalStops: 0,
      totalKm: 0,
      kind: VlogClipKind.custom,
      stopPosition: _nextCustomPosition(),
      spotName: _manifest.trailTitle,
      municipality: 'Custom JuanLog',
      isTrailRunning: false,
      frameStyle: _manifest.frameStyle,
    );
    if (saved != true || !mounted) return;
    await _reloadManifest();
  }

  /// Plan 130 WP-1: clips can be removed now, so "count + 1" could land on an
  /// existing clip and replace it. Use one past the highest position instead.
  int _nextCustomPosition() {
    var highest = 0;
    for (final c in _manifest.clips) {
      if (c.kind == VlogClipKind.custom && c.stopPosition > highest) {
        highest = c.stopPosition;
      }
    }
    return highest + 1;
  }

  /// Plan 130 WP-1: delete this whole vlog (trail or custom) from the phone.
  Future<void> _deleteVlog() async {
    if (_isCompiling) return;
    final ok = await confirmVlogDelete(
      context,
      title: 'DELETE VLOG?',
      message: vlogDeleteMessage(_manifest),
    );
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    await ref.read(trailVlogVaultProvider).deleteTrailVlog(_manifest.trailId);
    ref.read(trailVlogRevisionProvider.notifier).state++;
    if (messenger != null) {
      showPixelToastOn(messenger, 'Deleted ${_manifest.trailTitle}.');
    }
    if (mounted) navigator.pop();
  }

  /// Plan 130 WP-1: remove the recorded clip shown in the preview.
  Future<void> _removeClip(VlogCompileSegment seg) async {
    final kind = seg.clipKind;
    if (_isCompiling || kind == null) return;
    final last = _manifest.totalClips <= 1;
    final ok = await confirmVlogDelete(
      context,
      title: 'REMOVE CLIP?',
      message: last
          ? 'This is the last clip. Removing it deletes this JuanLog from '
              'this phone.'
          : 'Remove this clip from the vlog? It is deleted from this phone.',
      confirmLabel: 'REMOVE',
    );
    if (!ok || !mounted) return;
    final vault = ref.read(trailVlogVaultProvider);
    if (last) {
      final navigator = Navigator.of(context);
      await vault.deleteTrailVlog(_manifest.trailId);
      ref.read(trailVlogRevisionProvider.notifier).state++;
      if (mounted) navigator.pop();
      return;
    }
    await vault.deleteClip(
      _manifest.trailId,
      kind: kind,
      stopPosition: seg.stopPosition,
    );
    ref.read(trailVlogRevisionProvider.notifier).state++;
    await _reloadManifest();
  }

  Future<void> _reloadManifest() async {
    final fresh =
        await ref.read(trailVlogVaultProvider).loadManifest(_manifest.trailId);
    if (fresh == null || !mounted) return;
    setState(() {
      _manifest = fresh;
      _rebuildSegments();
    });
    unawaited(_loadThumbnails());
  }

  Future<void> _renameCustomVlog() async {
    final controller = TextEditingController(text: _manifest.trailTitle);
    final title = await showPixelDialog<String>(
      context: context,
      title: 'RENAME JUANLOG',
      content: PixelTextField(
        key: const ValueKey('vlog_studio_rename_field'),
        controller: controller,
        autofocus: true,
      ),
      actions: [
        Builder(
          builder: (dialogContext) => PixelButton(
            label: 'CANCEL',
            variant: PixelButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ),
        Builder(
          builder: (dialogContext) => PixelButton(
            key: const ValueKey('vlog_studio_rename_save'),
            label: 'SAVE',
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
          ),
        ),
      ],
    );
    controller.dispose();
    final clean = title?.trim() ?? '';
    if (clean.isEmpty || !mounted) return;
    // The old text field capped names at 60 characters; keep that limit.
    await ref.read(trailVlogVaultProvider).renameVlog(
          _manifest.trailId,
          clean.length > 60 ? clean.substring(0, 60) : clean,
        );
    ref.read(trailVlogRevisionProvider.notifier).state++;
    await _reloadManifest();
  }

  Future<void> _shareVlog() async {
    if (_isCompiling) return;
    final path = await _ensureCompiled();
    if (path == null || !mounted) return;
    try {
      await ref
          .read(vlogCompilerServiceProvider)
          .shareVlog(path, _manifest.trailTitle);
    } catch (_) {
      if (mounted) {
        setState(() => _statusMessage = 'Could not open share sheet.');
      }
    }
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _stepTimer = null;
    final p = _bgmPlayer;
    _bgmPlayer = null;
    if (p != null) {
      unawaited(p.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bool hasVipFrames =
        widget.hasVipFramesOverride ?? ref.watch(hasVipVlogFramesProvider);
    final activeSeg = _segments[_activeIndex];
    final totalDurationSec =
        _segments.fold<int>(0, (sum, s) => sum + s.durationMs) / 1000.0;
    final stopCoords = <double>[
      for (final s in widget.stops) ...[s.lng, s.lat],
    ];

    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          final previewHeight = (media.size.height * 0.36).clamp(130.0, 290.0);

          return Container(
            constraints: BoxConstraints(maxHeight: media.size.height * 0.94),
            decoration: const BoxDecoration(
              color: PixelPalette.paper,
              border: Border(
                top: BorderSide(color: PixelPalette.ink, width: 3),
              ),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.all(grid.px(2.5)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _manifest.isCustom
                                    ? 'JUANLOG STUDIO'
                                    : 'TRAIL VLOG STUDIO',
                                style: PixelType.title(
                                  context,
                                  color: PixelPalette.ink,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${_manifest.trailTitle.toUpperCase()} · '
                                '${vlogClipCount(_manifest.totalClips)} · '
                                '${totalDurationSec.toStringAsFixed(1)}S',
                                style: PixelType.small(
                                  context,
                                  color: PixelPalette.slate,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: grid.px(1)),
                        PixelButton(
                          key: const ValueKey('vlog_studio_delete_vlog'),
                          label: 'DEL',
                          variant: PixelButtonVariant.danger,
                          onPressed: _isCompiling
                              ? null
                              : () => unawaited(_deleteVlog()),
                        ),
                        SizedBox(width: grid.px(1)),
                        PixelButton(
                          key: const ValueKey('vlog_studio_close'),
                          label: 'CLOSE',
                          variant: PixelButtonVariant.secondary,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    SizedBox(height: grid.px(1)),

                    if (_manifest.isCustom) ...[
                      Row(
                        children: [
                          Expanded(
                            child: PixelButton(
                              key: const ValueKey('vlog_studio_add_clip'),
                              label: '+ ADD CLIP',
                              compact: true,
                              variant: PixelButtonVariant.primary,
                              onPressed: _isCompiling
                                  ? null
                                  : () => unawaited(_addCustomClip()),
                            ),
                          ),
                          SizedBox(width: grid.px(1)),
                          Expanded(
                            child: PixelButton(
                              key: const ValueKey('vlog_studio_rename'),
                              label: 'RENAME',
                              compact: true,
                              variant: PixelButtonVariant.secondary,
                              onPressed: _isCompiling
                                  ? null
                                  : () => unawaited(_renameCustomVlog()),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: grid.px(1)),
                    ],

                    // 9:16 Instant Storyboard Preview
                    Center(
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _isPlaying = !_isPlaying);
                          _syncPlaybackTimers();
                          unawaited(_syncAudio());
                        },
                        child: SizedBox(
                          height: previewHeight,
                          child: AspectRatio(
                            aspectRatio: 9 / 16,
                            child: Container(
                              key: const ValueKey('vlog_studio_preview'),
                              decoration: const BoxDecoration(
                                color: PixelPalette.woodNight,
                                border: Border.fromBorderSide(
                                  BorderSide(color: PixelPalette.ink, width: 2),
                                ),
                              ),
                              child: activeSeg.isOutro
                                  ? OutroStampCard(
                                      trailTitle: _manifest.trailTitle,
                                      totalStops: _manifest.totalStops,
                                      totalKm: _manifest.totalKm,
                                      rewardPoints: _manifest.rewardPoints,
                                      frameStyle: _manifest.frameStyle,
                                      routeCoords: widget.routeCoords,
                                      stopCoords: stopCoords,
                                    )
                                  : activeSeg.type == 'image_card'
                                      ? SkippedStopCard(
                                          stopPosition: activeSeg.stopPosition,
                                          totalStops: _manifest.totalStops,
                                          spotName: activeSeg.label,
                                          municipality: activeSeg.subLabel,
                                          frameStyle: _manifest.frameStyle,
                                          routeCoords: widget.routeCoords,
                                          stopCoords: stopCoords,
                                        )
                                      : _videoSegmentPreview(
                                          context,
                                          activeSeg,
                                          stopCoords,
                                        ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: grid.px(1)),

                    // Segment Stepper Strip
                    Row(
                      children: [
                        for (var i = 0; i < _segments.length; i++) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() => _activeIndex = i);
                                _syncPlaybackTimers();
                              },
                              child: Container(
                                height: 8,
                                decoration: BoxDecoration(
                                  color: i == _activeIndex
                                      ? PixelPalette.sun
                                      : (_segments[i].type == 'video'
                                          ? PixelPalette.green
                                          : PixelPalette.parchment),
                                  border: Border.all(
                                    color: PixelPalette.ink,
                                    width: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (i < _segments.length - 1)
                            const SizedBox(width: 2),
                        ],
                      ],
                    ),
                    if (activeSeg.type == 'video' &&
                        !activeSeg.isOutro &&
                        activeSeg.clipKind != null) ...[
                      SizedBox(height: grid.px(1)),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            'CLIP ${_activeIndex + 1}/${_segments.length} · ${(activeSeg.durationMs / 1000).toStringAsFixed(1)}S',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PixelType.small(
                              context,
                              color: PixelPalette.woodDeep,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                          PixelButton(
                            key: const ValueKey('vlog_studio_delete_clip'),
                            label: 'REMOVE CLIP',
                            compact: true,
                            variant: PixelButtonVariant.danger,
                            onPressed: _isCompiling
                                ? null
                                : () => unawaited(_removeClip(activeSeg)),
                          ),
                        ],
                      ),
                    ],
                    SizedBox(height: grid.px(1.5)),

                    // Frame Style Selector
                    Text(
                      'HUD FRAME',
                      style: PixelType.small(
                        context,
                        color: PixelPalette.woodDeep,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      key: const ValueKey('vlog_frame_selector'),
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final style in VlogFrameStyle.values)
                          PixelChip(
                            style.isPremium && !hasVipFrames
                                ? '${style.label} [VIP]'
                                : style.label,
                            key: ValueKey('vlog_frame_${style.key}'),
                            style: _manifest.frameStyle == style
                                ? PixelBoxStyle.gold
                                : PixelBoxStyle.parchment,
                            onTap: () => unawaited(
                                _selectFrameStyle(style, hasVipFrames)),
                          ),
                      ],
                    ),
                    SizedBox(height: grid.px(1.5)),

                    // Audio Mix Selector
                    Text(
                      'SOUNDTRACK',
                      style: PixelType.small(
                        context,
                        color: PixelPalette.woodDeep,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      key: const ValueKey('vlog_audio_selector'),
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final mode in VlogAudioMode.values)
                          PixelChip(
                            mode.label,
                            key: ValueKey('vlog_audio_${mode.key}'),
                            style: _manifest.audioMode == mode
                                ? PixelBoxStyle.green
                                : PixelBoxStyle.parchment,
                            textColor: _manifest.audioMode == mode
                                ? PixelPalette.paper
                                : PixelPalette.ink,
                            onTap: () => unawaited(_selectAudioMode(mode)),
                          ),
                      ],
                    ),

                    if (_statusMessage != null) ...[
                      SizedBox(height: grid.px(1.5)),
                      PixelPanel(
                        key: const ValueKey('vlog_studio_status'),
                        style: PixelBoxStyle.parchment,
                        padding: 1,
                        child: Text(
                          _statusMessage!,
                          textAlign: TextAlign.center,
                          style: PixelType.small(
                            context,
                            color: PixelPalette.ink,
                          ),
                        ),
                      ),
                    ],
                    SizedBox(height: grid.px(2)),

                    // Export Actions
                    Row(
                      children: [
                        Expanded(
                          child: PixelButton(
                            key: const ValueKey('vlog_save_gallery_button'),
                            label: 'SAVE MP4',
                            variant: PixelButtonVariant.secondary,
                            loading: _isCompiling,
                            onPressed: _isCompiling
                                ? null
                                : () => unawaited(_saveToGallery()),
                          ),
                        ),
                        SizedBox(width: grid.px(1.5)),
                        Expanded(
                          child: PixelButton(
                            key: const ValueKey('vlog_share_button'),
                            label: 'SHARE VLOG',
                            variant: PixelButtonVariant.primary,
                            loading: _isCompiling,
                            onPressed: _isCompiling
                                ? null
                                : () => unawaited(_shareVlog()),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _videoSegmentPreview(
    BuildContext context,
    VlogCompileSegment seg,
    List<double> stopCoords,
  ) {
    final thumbPath = _thumbs[seg.path];
    final badge = switch (seg.clipKind) {
      VlogClipKind.road => 'ROAD',
      VlogClipKind.custom => 'CLIP ${seg.stopPosition}',
      _ => '${seg.stopPosition}/${_manifest.totalStops}',
    };
    final totalSteps = _manifest.isCustom
        ? _manifest.totalClips
        : (_manifest.totalStops > 0
            ? _manifest.totalStops
            : _manifest.totalClips);
    final videoVolume = switch (_manifest.audioMode) {
      VlogAudioMode.bgmOnly => 0.0,
      VlogAudioMode.bgmMix => 0.65,
      VlogAudioMode.original => 1.0,
    };
    final durLabel = '${(seg.durationMs / 1000).toStringAsFixed(1)}S';
    final fallbackWidget = (thumbPath != null && File(thumbPath).existsSync())
        ? Image.file(File(thumbPath), fit: BoxFit.cover)
        : ColoredBox(
            color: PixelPalette.woodNight,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  _isPlaying ? 'PLAYING $durLabel CLIP' : 'PAUSED',
                  textAlign: TextAlign.center,
                  style: PixelType.small(context, color: PixelPalette.cream),
                ),
              ),
            ),
          );

    return Stack(
      fit: StackFit.expand,
      children: [
        VlogClipPlayer(
          key: ValueKey('studio_clip_${_activeIndex}_${seg.path}'),
          filePath: seg.path,
          playing: _isPlaying,
          looping: _segments.length <= 1,
          volume: videoVolume,
          onCompleted: _advanceSegment,
          fallback: fallbackWidget,
        ),
        PixelVlogFrameOverlay(
          frameStyle: _manifest.frameStyle,
          badgeText: badge,
          title: seg.label,
          subtitle: seg.subLabel,
          routeCoords: widget.routeCoords,
          stopCoords: stopCoords,
          currentStep: seg.stopPosition,
          totalSteps: totalSteps,
          totalKm: _manifest.totalKm,
          isCustom: _manifest.isCustom,
          topInset: 14,
          bottomInset: 14,
        ),
        if (!_isPlaying)
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: PixelPalette.ink.withValues(alpha: 0.84),
                border: Border.all(color: PixelPalette.sun, width: 2),
              ),
              child: Text(
                'PAUSED · TAP TO PLAY',
                style: PixelType.small(context, color: PixelPalette.cream)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }
}
