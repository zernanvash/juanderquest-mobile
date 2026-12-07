import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/theme/app_theme.dart';
import '../models/vlog_manifest.dart';
import '../services/trail_vlog_vault.dart';
import '../services/vlog_camera_adapter.dart';
import 'pixel_vlog_hud_overlay.dart';
import 'vlog_clip_player.dart';

/// Full-screen native-camera-style Pixel Viewfinder for Stop Check-In clips,
/// Road Moment clips and Custom JuanLogs.
///
/// Features:
/// - Full-screen edge-to-edge camera viewfinder with floating pixel HUD
/// - 3S / 5S clip duration toggle
/// - Instant looping video playback preview right after recording
/// - Smooth clip-by-clip multi-clip capture (`+ NEXT` stays in the warm camera)
/// - Never keeps CameraController alive when closed; warnings never block capture.
class PixelVlogRecorderSheet extends ConsumerStatefulWidget {
  final String trailId;
  final String trailTitle;
  final int totalStops;
  final double totalKm;
  final int rewardPoints;
  final VlogClipKind kind;
  final int stopPosition;
  final String? spotId;
  final String spotName;
  final String municipality;
  final double currentSpeedMs;
  final VlogFrameStyle frameStyle;
  final bool isTrailRunning;
  final bool isWithinStopTolerance;
  final double? distanceToStopMeters;
  final List<double> routeCoords;
  final List<double> stopCoords;

  const PixelVlogRecorderSheet({
    super.key,
    required this.trailId,
    required this.trailTitle,
    required this.totalStops,
    required this.totalKm,
    this.rewardPoints = 0,
    required this.kind,
    required this.stopPosition,
    this.spotId,
    required this.spotName,
    required this.municipality,
    this.currentSpeedMs = 0.0,
    this.frameStyle = VlogFrameStyle.defaultFrame,
    this.isTrailRunning = true,
    this.isWithinStopTolerance = true,
    this.distanceToStopMeters,
    this.routeCoords = const [],
    this.stopCoords = const [],
  });

  static Future<bool?> show(
    BuildContext context, {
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
    double currentSpeedMs = 0.0,
    VlogFrameStyle frameStyle = VlogFrameStyle.defaultFrame,
    bool isTrailRunning = true,
    bool isWithinStopTolerance = true,
    double? distanceToStopMeters,
    List<double> routeCoords = const [],
    List<double> stopCoords = const [],
  }) {
    return Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) => PixelVlogRecorderSheet(
          trailId: trailId,
          trailTitle: trailTitle,
          totalStops: totalStops,
          totalKm: totalKm,
          rewardPoints: rewardPoints,
          kind: kind,
          stopPosition: stopPosition,
          spotId: spotId,
          spotName: spotName,
          municipality: municipality,
          currentSpeedMs: currentSpeedMs,
          frameStyle: frameStyle,
          isTrailRunning: isTrailRunning,
          isWithinStopTolerance: isWithinStopTolerance,
          distanceToStopMeters: distanceToStopMeters,
          routeCoords: routeCoords,
          stopCoords: stopCoords,
        ),
      ),
    );
  }

  @override
  ConsumerState<PixelVlogRecorderSheet> createState() =>
      _PixelVlogRecorderSheetState();
}

class _PixelVlogRecorderSheetState
    extends ConsumerState<PixelVlogRecorderSheet> {
  static const _segments = 10;
  static const _tickMs = 100;

  late final VlogCameraAdapter _adapter;
  int _selectedDurationSec = 3; // 3 or 5 seconds
  late int _currentStopPosition;
  int _savedClipsInSession = 0;

  bool _initializing = true;
  bool _frontCamera = false;
  bool _isRecording = false;
  bool _isSaving = false;
  String? _capturedFilePath;
  int _capturedDurationMs = 3000;
  String? _error;
  int _elapsedMs = 0;
  Timer? _recordTimer;

  int get _clipDurationMs => _selectedDurationSec * 1000;
  bool get _isMovingTooFast => widget.currentSpeedMs > 3.0;
  bool get _supportsMultiClip => widget.kind == VlogClipKind.custom;

  /// Warning lines for the amber banner. Never used to block recording.
  List<String> get _warnings {
    final dist = widget.distanceToStopMeters;
    final isCustom = widget.kind == VlogClipKind.custom;
    return [
      if (isCustom || !widget.isTrailRunning)
        'NO ACTIVE TRAIL · SAVING AS CUSTOM VIDEO LOG',
      if (widget.isTrailRunning && !isCustom && !widget.isWithinStopTolerance)
        dist != null
            ? 'OUTSIDE STOP TOLERANCE (~${dist.round()} M AWAY) · WARNING ONLY'
            : 'OUTSIDE STOP TOLERANCE · WARNING ONLY',
      if (_isMovingTooFast)
        'MOVING FAST · PULL OVER WHEN SAFE. YOU CAN STILL RECORD',
    ];
  }

  @override
  void initState() {
    super.initState();
    _currentStopPosition = widget.stopPosition;
    _adapter = ref.read(vlogCameraAdapterFactoryProvider)();
    unawaited(_initCamera());
  }

  Future<void> _initCamera() async {
    setState(() {
      _initializing = true;
      _error = null;
    });
    try {
      await _adapter.initialize(
        frontCamera: _frontCamera,
        enableAudio: true,
      );
      if (!mounted) return;
      setState(() => _initializing = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'Camera unavailable. Check permissions and try again.';
      });
    }
  }

  Future<void> _flipCamera() async {
    if (_isRecording || _initializing || _capturedFilePath != null) return;
    _frontCamera = !_frontCamera;
    await _initCamera();
  }

  void _setDurationSec(int seconds) {
    if (_isRecording || _capturedFilePath != null || _isSaving) return;
    if (_selectedDurationSec == seconds) return;
    pixelTick(context);
    setState(() => _selectedDurationSec = seconds);
  }

  Future<void> _startRecording() async {
    if (_initializing || _isRecording || !_adapter.isInitialized) {
      return;
    }
    setState(() {
      _isRecording = true;
      _elapsedMs = 0;
      _error = null;
    });
    try {
      await _adapter.startRecording();
      if (!mounted) return;
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(
        const Duration(milliseconds: _tickMs),
        (timer) {
          if (!mounted) {
            timer.cancel();
            return;
          }
          final next = _elapsedMs + _tickMs;
          if (next >= _clipDurationMs) {
            timer.cancel();
            _recordTimer = null;
            _elapsedMs = _clipDurationMs;
            unawaited(_stopRecording());
          } else {
            setState(() => _elapsedMs = next);
          }
        },
      );
    } catch (_) {
      _recordTimer?.cancel();
      _recordTimer = null;
      if (mounted) {
        setState(() {
          _isRecording = false;
          _error = 'Could not start recording. Try again.';
        });
      }
    }
  }

  Future<void> _stopRecording() async {
    _recordTimer?.cancel();
    _recordTimer = null;
    if (!_isRecording) return;
    final recordedMs = _elapsedMs.clamp(1000, _clipDurationMs);
    try {
      final path = await _adapter.stopRecording();
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _elapsedMs = _clipDurationMs;
        _capturedDurationMs = recordedMs;
        _capturedFilePath = path;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isRecording = false;
          _error = 'Could not finish clip. Please retake.';
        });
      }
    }
  }

  Future<void> _retake() async {
    setState(() {
      _capturedFilePath = null;
      _elapsedMs = 0;
      _error = null;
    });
  }

  Future<void> _saveClip({required bool recordAnother}) async {
    final path = _capturedFilePath;
    if (path == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      await ref.read(trailVlogVaultProvider).saveClip(
            trailId: widget.trailId,
            trailTitle: widget.trailTitle,
            totalStops: widget.totalStops,
            totalKm: widget.totalKm,
            rewardPoints: widget.rewardPoints,
            kind: widget.kind,
            stopPosition: _currentStopPosition,
            spotId: widget.spotId,
            spotName: widget.spotName,
            municipality: widget.municipality,
            sourceFilePath: path,
            durationMs: _capturedDurationMs,
            cameraFacing: _frontCamera ? 'front' : 'back',
          );
      ref.read(trailVlogRevisionProvider.notifier).state++;
      if (!mounted) return;

      if (recordAnother) {
        final savedIdx = _savedClipsInSession + 1;
        setState(() {
          _isSaving = false;
          _savedClipsInSession = savedIdx;
          _currentStopPosition += 1;
          _capturedFilePath = null;
          _elapsedMs = 0;
          _error = null;
        });
        return;
      }

      await _adapter.dispose();
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = 'Could not save clip locally.';
        });
      }
    }
  }

  Future<void> _closeRecorder() async {
    if (_isSaving) return;
    if (_isRecording) {
      await _stopRecording();
    }
    await _adapter.dispose();
    if (mounted) {
      Navigator.of(context).pop(_savedClipsInSession > 0);
    }
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _recordTimer = null;
    unawaited(_adapter.dispose());
    super.dispose();
  }

  String _timeLabel() {
    final now = DateTime.now();
    final h24 = now.hour;
    final h12 = h24 == 0 ? 12 : (h24 > 12 ? h24 - 12 : h24);
    final min = now.minute.toString().padLeft(2, '0');
    final amPm = h24 >= 12 ? 'PM' : 'AM';
    return '$h12:$min $amPm';
  }

  @override
  Widget build(BuildContext context) {
    final headerLabel = switch (widget.kind) {
      VlogClipKind.stop =>
        'STOP $_currentStopPosition/${widget.totalStops} · ${widget.spotName}',
      VlogClipKind.road => 'ROAD CLIP · LEG $_currentStopPosition',
      VlogClipKind.custom => 'CLIP $_currentStopPosition · ${widget.spotName}',
    };
    final badgeText = switch (widget.kind) {
      VlogClipKind.stop => '$_currentStopPosition/${widget.totalStops}',
      VlogClipKind.road => 'ROAD',
      VlogClipKind.custom => 'CLIP $_currentStopPosition',
    };
    final remainingSec =
        ((_clipDurationMs - _elapsedMs) / 1000).clamp(0.0, 5.0);
    final filledSegments = ((_elapsedMs / _clipDurationMs) * _segments)
        .floor()
        .clamp(0, _segments);
    final isReviewing = _capturedFilePath != null;

    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          final durSecLabel = (_capturedDurationMs / 1000).toStringAsFixed(1);

          return Scaffold(
            backgroundColor: PixelPalette.ink,
            body: Stack(
              fit: StackFit.expand,
              children: [
                // 1. Full-screen live camera OR instant looping clip review
                if (isReviewing)
                  VlogClipPlayer(
                    key: ValueKey('review_${_capturedFilePath!}'),
                    filePath: _capturedFilePath!,
                    playing: true,
                    looping: true,
                    volume: 1.0,
                    fallback: ColoredBox(
                      color: PixelPalette.greenDeep,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            '${durSecLabel}S CLIP CAPTURED',
                            textAlign: TextAlign.center,
                            style: PixelType.title(
                              context,
                              color: PixelPalette.cream,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else if (_initializing)
                  const ColoredBox(
                    color: PixelPalette.woodNight,
                    child: Center(child: PixelLoader(label: 'Camera')),
                  )
                else
                  _adapter.buildPreview(context),

                // 2. Top gradient scrim for native-camera HUD legibility
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 150,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            PixelPalette.ink.withValues(alpha: 0.78),
                            PixelPalette.ink.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Bottom gradient scrim for controls
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 230,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            PixelPalette.ink.withValues(alpha: 0.88),
                            PixelPalette.ink.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // 3b. Subtle pixel viewfinder corner framing + live Brand & GPS Route Tracker
                Positioned.fill(
                  child: IgnorePointer(
                    child: PixelVlogFrameOverlay(
                      frameStyle: widget.frameStyle,
                      badgeText: badgeText,
                      title: widget.spotName,
                      subtitle: '${widget.municipality} · ${_timeLabel()}',
                      routeCoords: widget.routeCoords,
                      stopCoords: widget.stopCoords,
                      currentStep: _currentStopPosition,
                      totalSteps: widget.totalStops > 0
                          ? widget.totalStops
                          : (_savedClipsInSession + 1),
                      totalKm: widget.totalKm,
                      isCustom: widget.kind == VlogClipKind.custom,
                      showBrandTag: false,
                      showRouteTracker: false,
                      showLowerThird: false,
                      showDomainTag: false,
                    ),
                  ),
                ),

                // 4. Top HUD (Progress Bar, Close / Context / Flip, Brand + GPS Tracker, Warnings)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        grid.px(2),
                        grid.px(1.5),
                        grid.px(2),
                        0,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Top Stepped Pixel Countdown Bar
                          Row(
                            key: const ValueKey('vlog_countdown_bar'),
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    for (var i = 0; i < _segments; i++) ...[
                                      Expanded(
                                        child: Container(
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: i < filledSegments
                                                ? PixelPalette.red
                                                : PixelPalette.paper
                                                    .withValues(alpha: 0.35),
                                            border: Border.all(
                                              color: PixelPalette.ink,
                                              width: 1,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (i < _segments - 1)
                                        const SizedBox(width: 2),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                color: _isRecording
                                    ? PixelPalette.red
                                    : PixelPalette.ink.withValues(alpha: 0.65),
                                child: Text(
                                  '${remainingSec.toStringAsFixed(1)}S',
                                  style: PixelType.small(
                                    context,
                                    color: PixelPalette.white,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: grid.px(1.5)),

                          // Top Action Row
                          Row(
                            children: [
                              _hudButton(
                                context,
                                key: const ValueKey('vlog_close_button'),
                                label: 'X',
                                enabled: !_isSaving,
                                onTap: () => unawaited(_closeRecorder()),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 5),
                                  decoration: BoxDecoration(
                                    color:
                                        PixelPalette.ink.withValues(alpha: 0.6),
                                    border: Border.all(
                                      color: PixelPalette.paper
                                          .withValues(alpha: 0.35),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          headerLabel.toUpperCase(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: PixelType.small(
                                            context,
                                            color: PixelPalette.cream,
                                          ).copyWith(
                                              fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      if (_savedClipsInSession > 0) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 5, vertical: 1),
                                          color: PixelPalette.greenBright,
                                          child: Text(
                                            '$_savedClipsInSession SAVED',
                                            style: PixelType.small(
                                              context,
                                              color: PixelPalette.white,
                                            ).copyWith(
                                                fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _hudButton(
                                context,
                                key: const ValueKey('vlog_flip_camera_button'),
                                label: _frontCamera ? 'FRONT' : 'BACK',
                                enabled: !_isRecording &&
                                    !_initializing &&
                                    !isReviewing &&
                                    !_isSaving,
                                onTap: () => unawaited(_flipCamera()),
                              ),
                            ],
                          ),

                          if (isReviewing) ...[
                            const SizedBox(height: 8),
                            Center(
                              child: Container(
                                key: const ValueKey('vlog_captured_badge'),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: PixelPalette.greenDeep
                                      .withValues(alpha: 0.9),
                                  border: Border.all(
                                      color: PixelPalette.sun, width: 1.5),
                                ),
                                child: Text(
                                  'PREVIEW · ${durSecLabel}S CLIP',
                                  style: PixelType.small(
                                    context,
                                    color: PixelPalette.cream,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ],

                          if (_warnings.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Container(
                              key: const ValueKey('vlog_tolerance_warning'),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color:
                                    PixelPalette.sun.withValues(alpha: 0.92),
                                border: Border.all(
                                    color: PixelPalette.ink, width: 1.5),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final line in _warnings)
                                    Text(
                                      line,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: PixelType.small(
                                        context,
                                        color: PixelPalette.ink,
                                      ).copyWith(fontWeight: FontWeight.w700),
                                    ),
                                ],
                              ),
                            ),
                          ],

                          if (!_initializing &&
                              !isReviewing &&
                              !_adapter.isAudioEnabled) ...[
                            const SizedBox(height: 6),
                            Container(
                              key: const ValueKey('vlog_mic_off_notice'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              color: PixelPalette.ink.withValues(alpha: 0.8),
                              child: Text(
                                'MIC OFF · CHIPTUNE BGM WILL PLAY',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PixelType.small(
                                  context,
                                  color: PixelPalette.sunLight,
                                ),
                              ),
                            ),
                          ],

                          if (_error != null) ...[
                            const SizedBox(height: 6),
                            PixelPanel(
                              style: PixelBoxStyle.red,
                              padding: 1,
                              child: Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: PixelType.small(
                                  context,
                                  color: PixelPalette.white,
                                ),
                              ),
                            ),
                          ],

                          // Signature Brand Stamp + Racing/Strava GPS Route Tracker
                          if (MediaQuery.sizeOf(context).height >= 420) ...[
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                PixelVlogBrandTag(
                                    frameStyle: widget.frameStyle),
                                PixelVlogRouteTracker(
                                  frameStyle: widget.frameStyle,
                                  routeCoords: widget.routeCoords,
                                  stopCoords: widget.stopCoords,
                                  currentStep: _currentStopPosition,
                                  totalSteps: widget.totalStops > 0
                                      ? widget.totalStops
                                      : (_savedClipsInSession + 1),
                                  totalKm: widget.totalKm,
                                  isCustom: widget.kind == VlogClipKind.custom,
                                  width: 80,
                                  height: 86,
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

                // 5. Bottom Deck: Live Lower-Third Stamp + 3S/5S Toggle + Shutter / Review Bar
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        grid.px(2),
                        0,
                        grid.px(2),
                        grid.px(2),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PixelVlogLowerThird(
                            frameStyle: widget.frameStyle,
                            badgeText: badgeText,
                            title: widget.spotName,
                            subtitle:
                                '${widget.municipality} · ${_timeLabel()}',
                            currentStep: _currentStopPosition,
                            totalSteps: widget.totalStops > 0
                                ? widget.totalStops
                                : (_savedClipsInSession + 1),
                          ),
                          const SizedBox(height: 12),
                          if (isReviewing)
                            Row(
                              children: [
                                Expanded(
                                  child: PixelButton(
                                    key: const ValueKey('vlog_retake_button'),
                                    label: 'RETAKE',
                                    compact: true,
                                    variant: PixelButtonVariant.secondary,
                                    onPressed: _isSaving ? null : _retake,
                                  ),
                                ),
                                if (_supportsMultiClip) ...[
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: PixelButton(
                                      key: const ValueKey(
                                          'vlog_next_clip_button'),
                                      label: '+ NEXT',
                                      compact: true,
                                      variant: PixelButtonVariant.secondary,
                                      style: PixelBoxStyle.gold,
                                      onPressed: _isSaving
                                          ? null
                                          : () => unawaited(
                                              _saveClip(recordAnother: true)),
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PixelButton(
                                    key: const ValueKey('vlog_use_clip_button'),
                                    label: _savedClipsInSession > 0
                                        ? 'DONE (${_savedClipsInSession + 1})'
                                        : 'SAVE CLIP',
                                    compact: true,
                                    variant: PixelButtonVariant.primary,
                                    loading: _isSaving,
                                    onPressed: _isSaving
                                        ? null
                                        : () => unawaited(
                                            _saveClip(recordAnother: false)),
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            // 3S / 5S Duration Toggle + Optional Finish Session button
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _durationChip(context, 3),
                                const SizedBox(width: 8),
                                _durationChip(context, 5),
                                if (_savedClipsInSession > 0 &&
                                    !_isRecording) ...[
                                  const SizedBox(width: 10),
                                  PixelButton(
                                    key:
                                        const ValueKey('vlog_finish_session'),
                                    label: 'STUDIO ($_savedClipsInSession)',
                                    compact: true,
                                    variant: PixelButtonVariant.primary,
                                    onPressed: () =>
                                        unawaited(_closeRecorder()),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 10),
                            Center(
                              child: SizedBox(
                                height: 56,
                                width: 210,
                                child: PixelButton(
                                  key: const ValueKey('vlog_shutter_button'),
                                  label: _isRecording
                                      ? 'STOP · ${remainingSec.toStringAsFixed(1)}S'
                                      : 'REC ${_selectedDurationSec}S VLOG',
                                  variant: PixelButtonVariant.danger,
                                  style:
                                      _initializing ? null : PixelBoxStyle.red,
                                  onPressed: (_initializing ||
                                          !_adapter.isInitialized)
                                      ? null
                                      : (_isRecording
                                          ? (_elapsedMs >= 1000
                                              ? () =>
                                                  unawaited(_stopRecording())
                                              : null)
                                          : () => unawaited(_startRecording())),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _durationChip(BuildContext context, int sec) {
    final active = _selectedDurationSec == sec;
    final enabled = !_isRecording && !_isSaving;
    return GestureDetector(
      key: ValueKey('vlog_duration_${sec}s'),
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? () => _setDurationSec(sec) : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 52, minHeight: 36),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? PixelPalette.sun
                : PixelPalette.ink.withValues(alpha: 0.65),
            border: Border.all(
              color: active ? PixelPalette.ink : PixelPalette.paper,
              width: 2,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '${sec}S',
            style: PixelType.small(
              context,
              color: active ? PixelPalette.ink : PixelPalette.paper,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _hudButton(
    BuildContext context, {
    required Key key,
    required String label,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: enabled ? onTap : null,
      child: Container(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: enabled
              ? PixelPalette.parchment.withValues(alpha: 0.92)
              : PixelPalette.slate.withValues(alpha: 0.7),
          border: Border.all(color: PixelPalette.ink, width: 2),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          style: PixelType.small(
            context,
            color: enabled ? PixelPalette.ink : PixelPalette.mist,
          ).copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
