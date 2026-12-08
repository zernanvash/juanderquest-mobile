import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../map/engine/jdq_map.dart';
import '../../map/engine/jdq_map_canvas.dart';
import '../../map/engine/maplibre_jdq_map.dart';
import '../../onboarding/page_tutorials.dart';
import '../../trail/models/trail_models.dart';
import '../../trail/services/trails_api.dart';
import '../../trail_budget/services/trail_budget_vault.dart';
import '../../trail_budget/widgets/trail_budget_sheet.dart';
import '../../trail_vlog/models/vlog_manifest.dart';
import '../../trail_vlog/services/trail_vlog_vault.dart';
import '../../trail_vlog/widgets/pixel_vlog_recorder_sheet.dart';
import '../../trail_vlog/widgets/trail_vlog_studio_sheet.dart';
import '../models/route_model.dart';
import '../providers/active_trail_session_provider.dart';
import '../providers/navigation_provider.dart';
import '../services/location_stream_service.dart';
import '../services/wakelock_service.dart';
import '../widgets/adventure_arrive_overlay.dart';
import '../widgets/adventure_bottom_bar.dart';
import '../widgets/adventure_top_banner.dart';
import '../widgets/detour_sheet.dart';
import '../widgets/origin_picker_sheet.dart';
import '../widgets/route_preview_sheet.dart';
import '../widgets/route_preview_top_bar.dart';
import '../widgets/safety_disclaimer_sheet.dart';
import '../widgets/steps_sheet.dart';
import '../widgets/trail_offer_sheet.dart';

class NavigationScreen extends ConsumerStatefulWidget {
  final NavTarget destination;
  final String? initialTrailId;
  final String? initialFrom;

  const NavigationScreen({
    super.key,
    required this.destination,
    this.initialTrailId,
    this.initialFrom,
  });

  @override
  ConsumerState<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends ConsumerState<NavigationScreen>
    with WidgetsBindingObserver {
  late final JdqMap _nativeMap;
  late final Future<String> _style;
  RouteModel? _lastFittedRoute;
  // Preview camera: set when the user pans/zooms; a re-fetch of the same route then keeps
  // their view (see build()).
  bool _userMovedPreviewCamera = false;
  String? _lastFitKey;

  /// Same route ≈ same endpoints (~100 m) and same shape size; GPS jitter doesn't change it.
  static String _routeFitKey(RouteModel r) {
    String p(LatLng c) =>
        '${c.latitude.toStringAsFixed(3)},${c.longitude.toStringAsFixed(3)}';
    return '${p(r.coordinates.first)}|${p(r.coordinates.last)}|${r.coordinates.length ~/ 20}';
  }
  // Plan 124d: the GPS stream lives in the app-scoped session, so the trail
  // keeps running when this screen closes or the app goes to the background.
  late final ActiveTrailSessionNotifier _session;
  JdqRouteOverlay? _lastOverlay;
  WakelockService? _wakelockService;
  Timer? _pulseTimer;
  bool _pulseFrame = false;
  TrailVlogManifest? _vlogManifest;
  String? _loadedVlogTrailId;
  int _loadedVlogRevision = -1;

  void _syncVlogManifest(NavigationState navState, int revision) {
    final trailId = navState.selectedTrail?.id;
    if (trailId == null) {
      if (_vlogManifest != null || _loadedVlogTrailId != null) {
        _vlogManifest = null;
        _loadedVlogTrailId = null;
        _loadedVlogRevision = revision;
      }
      return;
    }
    if (_loadedVlogTrailId == trailId && _loadedVlogRevision == revision) {
      return;
    }
    _loadedVlogTrailId = trailId;
    _loadedVlogRevision = revision;
    unawaited(_loadVlogManifest(trailId));
  }

  Future<void> _loadVlogManifest(String trailId) async {
    try {
      final manifest =
          await ref.read(trailVlogVaultProvider).loadManifest(trailId);
      if (!mounted || _loadedVlogTrailId != trailId) return;
      setState(() => _vlogManifest = manifest);
    } catch (_) {
      // Ignore in headless tests without platform path_provider.
    }
  }

  Future<void> _openVlogRecorder({
    required NavigationState navState,
    required VlogClipKind kind,
    required int stopPosition,
    String? spotId,
    required String spotName,
    required String municipality,
  }) async {
    final trail = navState.selectedTrail;
    if (trail == null) return;
    // Plan 124d: moving fast / outside the stop range are warnings inside the
    // recorder (owner: "just warning but they can still use the vlog").
    final next = navState.nextUncheckedStop;
    final pos = navState.currentPosition;
    final distToStop =
        (kind == VlogClipKind.road && next != null && pos != null)
            ? Geolocator.distanceBetween(
                pos.latitude, pos.longitude, next.lat, next.lng)
            : null;
    _pulseTimer?.cancel();
    _pulseTimer = null;
    final routeCoords = <double>[
      for (final p in navState.route?.coordinates ?? const <LatLng>[]) ...[
        p.longitude,
        p.latitude,
      ],
    ];
    final stopCoords = <double>[
      for (final s in trail.stops) ...[s.lng, s.lat],
    ];
    await PixelVlogRecorderSheet.show(
      context,
      trailId: trail.id,
      trailTitle: trail.title,
      totalStops: trail.stops.isNotEmpty ? trail.stops.length : trail.stopCount,
      totalKm: trail.totalKm,
      rewardPoints: navState.trailCompletionReward ?? trail.rewardPoints,
      kind: kind,
      stopPosition: stopPosition,
      spotId: spotId,
      spotName: spotName,
      municipality: municipality,
      currentSpeedMs: navState.currentSpeedMs,
      frameStyle: _vlogManifest?.frameStyle ?? VlogFrameStyle.defaultFrame,
      isTrailRunning: navState.isAdventureActive,
      isWithinStopTolerance:
          kind != VlogClipKind.road || navState.isWithinCheckinRadius,
      distanceToStopMeters: distToStop,
      routeCoords: routeCoords,
      stopCoords: stopCoords,
    );
    if (mounted) {
      unawaited(_loadVlogManifest(trail.id));
    }
  }

  Future<void> _openTrailVlogStudio(NavigationState navState) async {
    final trail = navState.selectedTrail;
    if (trail == null) return;
    final totalStops =
        trail.stops.isNotEmpty ? trail.stops.length : trail.stopCount;
    final reward = navState.trailCompletionReward ?? trail.rewardPoints;
    final manifest = _vlogManifest ??
        await ref.read(trailVlogVaultProvider).ensureManifest(
              trailId: trail.id,
              trailTitle: trail.title,
              totalStops: totalStops,
              totalKm: trail.totalKm,
              rewardPoints: reward,
            );
    if (!mounted) return;
    final routeCoords = <double>[
      for (final p in navState.route?.coordinates ?? const <LatLng>[]) ...[
        p.longitude,
        p.latitude,
      ],
    ];
    await TrailVlogStudioSheet.show(
      context,
      manifest: manifest.copyWith(
        rewardPoints: reward > 0 ? reward : manifest.rewardPoints,
      ),
      stops: trail.stops,
      routeCoords: routeCoords,
    );
  }

  void _syncPulseTimer(BuildContext context, NavigationState navState) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final isMoving =
        navState.isAdventureActive && navState.currentSpeedMs > 0.3;
    final needsRecenterBlink =
        navState.isAdventureActive && !navState.isCameraFollowing;
    final shouldPulse = !reduce &&
        (!navState.isAdventureActive || isMoving || needsRecenterBlink);
    if (shouldPulse) {
      _pulseTimer ??= Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!mounted) return;
        setState(() => _pulseFrame = !_pulseFrame);
      });
    } else {
      _pulseTimer?.cancel();
      _pulseTimer = null;
      if (_pulseFrame) {
        _pulseFrame = false;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _wakelockService = ref.read(wakelockServiceProvider);
    _nativeMap = ref.read(jdqMapFactoryProvider)();
    _style = ref.read(mapStyleProvider.future);
    _session = ref.read(activeTrailSessionProvider.notifier);
    _session.attachScreen();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Re-opened while the trail runs in the background: keep its state.
      if (ref.read(navigationProvider(widget.destination)).isAdventureActive) {
        _resumeLiveNavigation();
        return;
      }
      _applyInitialParams();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      // Plan 124d: GPS keeps running in the session; only the screen lock ends.
      unawaited(_wakelockService?.disable());
    } else if (state == AppLifecycleState.resumed) {
      final navState = ref.read(navigationProvider(widget.destination));
      if (navState.isAdventureActive) {
        _resumeLiveNavigation();
      }
    }
  }

  void _applyInitialParams() {
    final notifier = ref.read(navigationProvider(widget.destination).notifier);

    if (widget.initialFrom != null) {
      if (widget.initialFrom == 'gps') {
        notifier.acquireCurrentLocation();
      } else {
        final originMatch = kTripOrigins.where(
          (o) =>
              o.name.toLowerCase() == widget.initialFrom!.toLowerCase() ||
              o.name.toLowerCase().contains(widget.initialFrom!.toLowerCase()),
        );
        if (originMatch.isNotEmpty) {
          final matched = originMatch.first;
          notifier.setOrigin(NavOrigin(
            name: matched.name,
            point: matched.point,
            isGps: false,
          ));
        }
      }
    }

    if (widget.initialTrailId != null) {
      ref
          .read(trailsApiProvider)
          .fetchTrail(widget.initialTrailId!)
          .then((detail) {
        if (mounted) {
          notifier.selectTrail(detail);
        }
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseTimer?.cancel();
    _pulseTimer = null;
    _session.detachScreen();
    _wakelockService?.disable();
    _nativeMap.dispose();
    super.dispose();
  }

  Future<void> _handleStartAdventure() async {
    final navState = ref.read(navigationProvider(widget.destination));
    final notifier = ref.read(navigationProvider(widget.destination).notifier);
    if (navState.route == null || navState.isFindingGps) return;

    final accepted =
        await SafetyDisclaimerSheet.ensureSafetyAcknowledged(context);
    if (!accepted || !mounted) return;

    final locationService = ref.read(locationStreamServiceProvider);
    final hasPermission = await locationService.checkPermission();
    if (hasPermission == LocationPermission.denied) {
      final req = await locationService.requestPermission();
      if (req == LocationPermission.denied ||
          req == LocationPermission.deniedForever) {
        if (mounted) {
          showPixelToast(
            context,
            'Location permission is required for live navigation.',
          );
        }
        return;
      }
    } else if (hasPermission == LocationPermission.deniedForever) {
      if (mounted) {
        showPixelToast(
          context,
          'Location permission is required for live navigation.',
        );
      }
      return;
    }

    // Bug A1 (§4 rule 1): wait for a GPS fix, set origin, re-fetch route from there
    final acquired =
        await notifier.acquireStartFixAndFetchRoute(locationService);
    if (!acquired || !mounted) {
      if (mounted) {
        final err = ref.read(navigationProvider(widget.destination)).error;
        if (err != null) {
          showPixelToast(context, err);
        }
      }
      return;
    }

    await ref.read(wakelockServiceProvider).enable();
    notifier.startAdventure();

    final freshState = ref.read(navigationProvider(widget.destination));
    final startPos = freshState.currentPosition;
    final startPoint = freshState.effectiveOriginPoint;

    _session.start(widget.destination);

    unawaited(_nativeMap.easeTo(
      startPoint,
      16.5,
      bearing: startPos != null && startPos.speed > 1.0 && startPos.heading >= 0
          ? startPos.heading
          : null,
      tilt: 45.0,
    ));
  }

  Future<void> _resumeLiveNavigation() async {
    await ref.read(wakelockServiceProvider).enable();
    if (!_session.isListening) {
      _session.start(widget.destination);
    }
  }

  /// Follow the GPS fixes the session forwards (camera only).
  void _followFix(Position? previous, Position? pos) {
    if (pos == null || identical(previous, pos)) return;
    final current = ref.read(navigationProvider(widget.destination));
    if (!current.isAdventureActive || !current.isCameraFollowing) return;
    unawaited(_nativeMap.easeTo(
      LatLng(pos.latitude, pos.longitude),
      16.5,
      bearing: pos.speed > 1.0 && pos.heading >= 0 ? pos.heading : null,
      tilt: 45.0,
    ));
  }

  Future<void> _stopLiveNavigation({required bool keepAdventureState}) async {
    try {
      await ref.read(wakelockServiceProvider).disable();
    } catch (_) {
      await _wakelockService?.disable();
    }
    if (!keepAdventureState && mounted) {
      // END TRAIL: stops GPS + notifications and ends the adventure.
      await _session.stop();
    }
  }

  Future<void> _confirmEndAdventure() async {
    final confirmed = await showPixelSheet<bool>(
      context: context,
      title: 'END ADVENTURE?',
      builder: (context) {
        final grid = PixelGrid.of(context);
        return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Return to route planning?',
                  style: PixelType.body(context, color: PixelPalette.woodMid),
                ),
                SizedBox(height: grid.px(2)),
                Row(
                  children: [
                    Expanded(
                      child: PixelButton(
                        key: const ValueKey('nav_end_adventure_cancel'),
                        label: 'CANCEL',
                        variant: PixelButtonVariant.secondary,
                        onPressed: () => Navigator.of(context).pop(false),
                      ),
                    ),
                    SizedBox(width: grid.px(1)),
                    Expanded(
                      flex: 2,
                      child: PixelButton(
                        key: const ValueKey('nav_end_adventure_confirm'),
                        label: 'END ADVENTURE',
                        variant: PixelButtonVariant.primary,
                        onPressed: () => Navigator.of(context).pop(true),
                      ),
                    ),
                  ],
                ),
              ],
        );
      },
    );

    if (confirmed == true && mounted) {
      await _stopLiveNavigation(keepAdventureState: false);
    }
  }

  void _syncOverlay(JdqRouteOverlay? overlay) {
    if (overlay == null && _lastOverlay == null) return;
    _lastOverlay = overlay;
    unawaited(_nativeMap.setRouteOverlay(overlay));
  }

  void _fitRouteBounds(RouteModel route, LatLng? origin) {
    if (route.coordinates.isEmpty) return;

    final points = <LatLng>[...route.coordinates];
    if (origin != null) points.add(origin);
    points.add(LatLng(widget.destination.lat, widget.destination.lng));

    double minLat = 90.0, maxLat = -90.0;
    double minLng = 180.0, maxLng = -180.0;
    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    unawaited(_nativeMap.fitBounds(
      LatLng(minLat, minLng),
      LatLng(maxLat, maxLng),
      const EdgeInsets.only(top: 140, left: 40, right: 40, bottom: 220),
    ));
  }

  void _focusStep(int stepIndex, RouteModel route) {
    ref
        .read(navigationProvider(widget.destination).notifier)
        .setActiveStep(stepIndex);

    if (route.coordinates.isEmpty) return;

    final ratio = stepIndex /
        (route.maneuvers.length > 1 ? route.maneuvers.length - 1 : 1);
    final targetIndex = (ratio * (route.coordinates.length - 1))
        .clamp(0, route.coordinates.length - 1)
        .toInt();
    final targetCoord = route.coordinates[targetIndex];

    unawaited(_nativeMap.easeTo(targetCoord, 15.5));
  }

  @override
  Widget build(BuildContext context) {
    final navState = ref.watch(navigationProvider(widget.destination));
    ref.listen<Position?>(
      navigationProvider(widget.destination).select((s) => s.currentPosition),
      _followFix,
    );
    final vlogRev = ref.watch(trailVlogRevisionProvider);
    _syncVlogManifest(navState, vlogRev);
    _syncPulseTimer(context, navState);
    final notifier = ref.read(navigationProvider(widget.destination).notifier);
    final route = navState.route;
    final originPoint = navState.effectiveOriginPoint;
    final overlay = navState.buildRouteOverlay(
      startPulsed: !navState.isAdventureActive && _pulseFrame,
      puckPulsed: navState.isAdventureActive &&
          navState.currentSpeedMs > 0.3 &&
          _pulseFrame,
    );

    _syncOverlay(overlay);

    // Auto-fit bounds in preview when a new route arrives. Once the user has moved/zoomed the
    // map, a re-fetch of the same route (GPS refresh) must not snap the camera back; only a
    // genuinely different route (other start/end/shape) re-fits.
    if (route != null &&
        !navState.isAdventureActive &&
        !identical(route, _lastFittedRoute) &&
        route.coordinates.isNotEmpty) {
      final fittedTarget = route;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            !ref
                .read(navigationProvider(widget.destination))
                .isAdventureActive &&
            !identical(_lastFittedRoute, fittedTarget)) {
          _lastFittedRoute = fittedTarget;
          final key = _routeFitKey(fittedTarget);
          if (!_userMovedPreviewCamera || key != _lastFitKey) {
            _lastFitKey = key;
            _userMovedPreviewCamera = false;
            _fitRouteBounds(fittedTarget, originPoint);
          }
        }
      });
    }

    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          final canPop = Navigator.of(context).canPop();

          return PageTutorialHost(
            page: TutorialPage.questPlay,
            stepsBuilder: (ctx) =>
                buildPageTutorialSteps(ctx, TutorialPage.questPlay),
            child: Scaffold(
              backgroundColor: PixelPalette.paper,
              body: Stack(
                fit: StackFit.expand,
                children: [
                // 1. Full-screen Vector Map Canvas
                Listener(
                  onPointerDown: (_) {
                    if (!navState.isAdventureActive) {
                      _userMovedPreviewCamera = true;
                    }
                    if (navState.isAdventureActive &&
                        navState.isCameraFollowing) {
                      notifier.setCameraFollowing(false);
                    }
                  },
                  child: JdqMapCanvas(
                    map: _nativeMap,
                    style: _style,
                    fallback: const ColoredBox(
                      color: PixelPalette.paper,
                      child: Center(
                        child: Text(
                          'Offline Map Mode',
                          style: TextStyle(fontFamily: 'Silkscreen'),
                        ),
                      ),
                    ),
                    onFallback: () {},
                  ),
                ),

                if (!navState.isAdventureActive) ...[
                  // 2. Preview Top Bar (Back + TO destination)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: RoutePreviewTopBar(
                      toLabel: widget.destination.name,
                      isTrail: navState.selectedTrail != null,
                      onBack: canPop
                          ? () => Navigator.of(context).maybePop()
                          : null,
                    ),
                  ),
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 56,
                    right: 12,
                    child: const TutorialHelpButton(
                        page: TutorialPage.questPlay),
                  ),

                  // 3. Preview Bottom Sheet
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: RoutePreviewSheet(
                      navState: navState,
                      onSelectCosting: notifier.setCosting,
                      onChangeOrigin: () {
                        OriginPickerSheet.show(
                          context,
                          currentOrigin: navState.origin,
                          onSelect: notifier.setOrigin,
                          avoidCongested: navState.avoidCongested,
                          onToggleAvoidCongested: notifier.toggleAvoidCongested,
                          selectedDetoursCount: navState.selectedDetours.length,
                          onOpenDetours: navState.isDirectRoute
                              ? () => _openDetours(navState, notifier)
                              : null,
                        );
                      },
                      onSelectDirect: notifier.selectDirectRoute,
                      onSelectTrail: (trail) {
                        if (trail.isUnlocked) {
                          unawaited(notifier.selectUnlockedTrail(trail.id));
                        } else {
                          _openTrailOffer(trail, notifier);
                        }
                      },
                      onInspectTrail: (trail) =>
                          _openTrailOffer(trail, notifier),
                      onOpenSteps: () {
                        if (route != null && route.maneuvers.isNotEmpty) {
                          StepsSheet.show(
                            context,
                            maneuvers: route.maneuvers,
                            activeStepIndex: navState.activeStepIndex,
                            onStepSelected: (idx) => _focusStep(idx, route),
                          );
                        }
                      },
                      onGo: () => unawaited(_handleStartAdventure()),
                      onRetry: () => notifier.fetchRoute(),
                      onRetryTrails: () => notifier.fetchNearbyTrails(),
                    ),
                  ),
                ] else ...[
                  // Adventure Top Banner (safe-area aware, tap opens StepsSheet)
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 8,
                    left: 12,
                    right: 12,
                    child: AdventureTopBanner(
                      currentManeuver: navState.currentManeuver,
                      distanceToManeuverM: navState.distanceToManeuverM,
                      upcomingManeuvers: navState.upcomingManeuvers,
                      isRerouting: navState.isRerouting,
                      onOpenSteps: () {
                        if (route != null && route.maneuvers.isNotEmpty) {
                          StepsSheet.show(
                            context,
                            maneuvers: route.maneuvers,
                            activeStepIndex: navState.activeStepIndex,
                            onStepSelected: (idx) => _focusStep(idx, route),
                          );
                        }
                      },
                    ),
                  ),

                  // Loading Toast (driving only)
                  if (navState.isLoadingRoute)
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 110,
                      left: grid.px(4),
                      right: grid.px(4),
                      child: Center(
                        child: PixelPanel(
                          style: PixelBoxStyle.parchment,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const PixelLoader(label: 'Routing', artPx: 6),
                              SizedBox(width: grid.px(2)),
                              Flexible(
                                child: Text(
                                  'Calculating Valhalla road network...',
                                  style: PixelType.body(context),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // Error Toast Banner (driving only)
                  if (navState.error != null)
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 110,
                      left: grid.px(4),
                      right: grid.px(4),
                      child: PixelPanel(
                        style: PixelBoxStyle.gold,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                navState.error!,
                                style: PixelType.body(
                                  context,
                                  color: PixelPalette.goldDeep,
                                ),
                              ),
                            ),
                            SizedBox(width: grid.px(1)),
                            PixelButton(
                              key: const ValueKey('nav_error_retry'),
                              label: 'Retry',
                              variant: PixelButtonVariant.secondary,
                              onPressed: () => notifier.fetchRoute(),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Driving bottom stack: Speed box + Mute/Re-centre + Bottom bar
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Speed box (hidden if unknown or compact landscape)
                              if (navState.currentPosition != null &&
                                  navState.currentSpeedMs >= 0 &&
                                  MediaQuery.orientationOf(context) !=
                                      Orientation.landscape &&
                                  MediaQuery.sizeOf(context).height >= 450)
                                _speedBox(context, navState.currentSpeedMs)
                              else
                                const SizedBox.shrink(),

                              // Right-edge 48dp square controls
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (navState.selectedTrail != null &&
                                      !navState.isTrailCompleted) ...[
                                    _budgetPill(navState),
                                    const SizedBox(height: 8),
                                    _squareMapButton(
                                      key: const ValueKey('nav_road_vlog_clip'),
                                      label: '+CLIP',
                                      semanticLabel:
                                          'Record 3 second road vlog clip',
                                      isHighlighted: _vlogManifest?.roadClipForLeg(
                                              navState.currentStopNumber) !=
                                          null,
                                      onTap: () => unawaited(
                                        _openVlogRecorder(
                                          navState: navState,
                                          kind: VlogClipKind.road,
                                          stopPosition:
                                              navState.currentStopNumber,
                                          spotName: 'On The Road',
                                          municipality: navState
                                                  .nextUncheckedStop
                                                  ?.municipality ??
                                              'Pangasinan',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    if ((_vlogManifest?.totalClips ?? 0) > 0) ...[
                                      _squareMapButton(
                                        key: const ValueKey(
                                            'nav_open_vlog_studio'),
                                        label: 'VLOG',
                                        semanticLabel: 'Open Trail Vlog Studio',
                                        isHighlighted: true,
                                        onTap: () => unawaited(
                                          _openTrailVlogStudio(navState),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                    ],
                                  ],
                                  _squareMapButton(
                                    key: const ValueKey('nav_mute_button'),
                                    label:
                                        navState.isVoiceMuted ? 'MUTE' : 'VOX',
                                    semanticLabel: navState.isVoiceMuted
                                        ? 'Unmute voice'
                                        : 'Mute voice',
                                    isHighlighted: false,
                                    onTap: notifier.toggleVoiceMuted,
                                  ),
                                  const SizedBox(height: 8),
                                  _squareMapButton(
                                    key: const ValueKey('nav_recenter'),
                                    label: 'CTR',
                                    semanticLabel: 'Re-centre map',
                                    isHighlighted: !navState.isCameraFollowing,
                                    blinkDim: !navState.isCameraFollowing &&
                                        _pulseFrame,
                                    onTap: () {
                                      notifier.setCameraFollowing(true);
                                      if (navState.currentPosition != null) {
                                        unawaited(_nativeMap.easeTo(
                                          LatLng(
                                            navState.currentPosition!.latitude,
                                            navState.currentPosition!.longitude,
                                          ),
                                          16.5,
                                          bearing:
                                              navState.currentPosition!.speed >
                                                      1.0
                                                  ? navState
                                                      .currentPosition!.heading
                                                  : null,
                                          tilt: 45.0,
                                        ));
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        AdventureBottomBar(
                          summary: route?.summary ?? const RouteSummary.empty(),
                          selectedTrail: navState.selectedTrail,
                          nextStop: navState.nextUncheckedStop,
                          totalStops: navState.totalTrailStops,
                          currentStopNumber: navState.currentStopNumber,
                          isWithinCheckinRadius: navState.isWithinCheckinRadius,
                          currentSpeedMs: navState.currentSpeedMs,
                          isCheckingIn: navState.isCheckingIn,
                          hasArrivedDirect: navState.hasArrivedDirect,
                          isTrailCompleted: navState.isTrailCompleted,
                          trailRewardPoints:
                              navState.trailCompletionReward ?? 0,
                          remainingDistanceMeters:
                              navState.remainingDistanceMeters,
                          remainingDurationSeconds:
                              navState.remainingDurationSeconds,
                          distanceToStopMeters: navState.nextUncheckedStop !=
                                  null
                              ? Geolocator.distanceBetween(
                                  navState.effectiveOriginPoint.latitude,
                                  navState.effectiveOriginPoint.longitude,
                                  navState.nextUncheckedStop!.point.latitude,
                                  navState.nextUncheckedStop!.point.longitude,
                                )
                              : null,
                          isDegraded: route?.isStraightLineFallback == true,
                          onCheckIn: () => notifier.checkInCurrentStop(),
                          onOpenSteps: () {
                            if (route != null && route.maneuvers.isNotEmpty) {
                              StepsSheet.show(
                                context,
                                maneuvers: route.maneuvers,
                                activeStepIndex: navState.activeStepIndex,
                                onStepSelected: (idx) => _focusStep(idx, route),
                              );
                            }
                          },
                          onEnd: _confirmEndAdventure,
                        ),
                      ],
                    ),
                  ),

                  // Centred Check-In / Arrival / Completion Overlay Card
                  if (navState.lastCheckedInStop != null ||
                      navState.isTrailCompleted ||
                      navState.hasArrivedDirect)
                    Positioned.fill(
                      child: AdventureArriveOverlay(
                        checkedInStop: navState.lastCheckedInStop,
                        nextStop: navState.nextUncheckedStop,
                        stops: navState.selectedTrail?.stops ?? const [],
                        totalStops: navState.totalTrailStops,
                        isTrailCompleted: navState.isTrailCompleted,
                        trailTitle: navState.selectedTrail?.title,
                        trailRewardPoints: navState.trailCompletionReward,
                        hasArrivedDirect: navState.hasArrivedDirect,
                        destinationName: widget.destination.name,
                        tripMinutes: route != null
                            ? (route.summary.durationSeconds / 60).ceil()
                            : null,
                        tripKm: route?.summary.distanceKm,
                        hasStopVlogClip: navState.lastCheckedInStop != null &&
                            (_vlogManifest?.hasStopClip(
                                    navState.lastCheckedInStop!.position) ??
                                false),
                        hasFinalStopVlogClip: navState.selectedTrail != null &&
                            navState.selectedTrail!.stops.isNotEmpty &&
                            (_vlogManifest?.hasStopClip(
                                    navState.selectedTrail!.stops.last.position) ??
                                false),
                        isMovingTooFast: navState.currentSpeedMs > 3.0,
                        vlogClipCount: _vlogManifest?.totalClips ?? 0,
                        onRecordStopVlog: navState.lastCheckedInStop != null
                            ? () {
                                final stop = navState.lastCheckedInStop!;
                                unawaited(_openVlogRecorder(
                                  navState: navState,
                                  kind: VlogClipKind.stop,
                                  stopPosition: stop.position,
                                  spotId: stop.spotId,
                                  spotName: stop.name,
                                  municipality: stop.municipality,
                                ));
                              }
                            : null,
                        onRecordFinalStopVlog: navState.isTrailCompleted &&
                                navState.selectedTrail != null &&
                                navState.selectedTrail!.stops.isNotEmpty
                            ? () {
                                final finalStop =
                                    navState.selectedTrail!.stops.last;
                                unawaited(_openVlogRecorder(
                                  navState: navState,
                                  kind: VlogClipKind.stop,
                                  stopPosition: finalStop.position,
                                  spotId: finalStop.spotId,
                                  spotName: finalStop.name,
                                  municipality: finalStop.municipality,
                                ));
                              }
                            : null,
                        onOpenTrailVlogStudio: navState.isTrailCompleted &&
                                navState.selectedTrail != null
                            ? () => unawaited(_openTrailVlogStudio(navState))
                            : null,
                        onLogExpense: navState.selectedTrail != null &&
                                navState.lastCheckedInStop != null
                            ? () => unawaited(_openTrailBudget(
                                  navState,
                                  stopPosition:
                                      navState.lastCheckedInStop!.position,
                                  openLogForm: true,
                                ))
                            : null,
                        onContinueCheckIn: () =>
                            unawaited(notifier.continueAfterCheckIn()),
                        onDone: () {
                          _stopLiveNavigation(keepAdventureState: false);
                          if (canPop) {
                            Navigator.of(context).maybePop();
                          }
                        },
                      ),
                    ),
                ],
              ],
            ),
            ),
          );
        },
      ),
    );
  }

  void _openTrailOffer(NearbyTrail trail, NavigationNotifier notifier) {
    TrailOfferSheet.show(
      context,
      trail: trail,
      onChoose: notifier.selectTrail,
    );
  }

  Widget _speedBox(BuildContext context, double speedMs) {
    final rawKmh = speedMs * 3.6;
    final kmh = rawKmh < 1.0 ? 0 : rawKmh.round().clamp(0, 999);
    return Container(
      key: const ValueKey('nav_speed_box'),
      width: 56,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: const BoxDecoration(
        color: PixelPalette.cream,
        border: Border.fromBorderSide(
          BorderSide(color: PixelPalette.ink, width: 2),
        ),
        boxShadow: [
          BoxShadow(
            color: PixelPalette.ink,
            offset: Offset(3, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$kmh',
              maxLines: 1,
              style: PixelType.title(context, color: PixelPalette.ink),
            ),
          ),
          Text(
            'KM/H',
            maxLines: 1,
            style: PixelType.small(context, color: PixelPalette.slate),
          ),
        ],
      ),
    );
  }

  /// Plan 132: opens the trip purse for the active trail.
  Future<void> _openTrailBudget(
    NavigationState navState, {
    int? stopPosition,
    bool openLogForm = false,
  }) async {
    final trail = navState.selectedTrail;
    if (trail == null) return;
    await TrailBudgetSheet.show(
      context,
      trailId: trail.id,
      trailTitle: trail.title,
      totalKm: trail.totalKm,
      totalMinutes: trail.totalMinutes,
      stops: trail.stops,
      initialStopPosition: stopPosition,
      initialTab:
          openLogForm ? TrailBudgetTab.expenses : TrailBudgetTab.allocate,
      openLogForm: openLogForm,
    );
  }

  /// Plan 132: `₱spent/₱budget` pill on the trail HUD; amber near the limit,
  /// red when over.
  Widget _budgetPill(NavigationState navState) {
    final trail = navState.selectedTrail!;
    final plan = ref.watch(trailBudgetProvider(trail.id)).valueOrNull;
    final label = trailBudgetShortLabel(plan);
    final bg = plan == null
        ? PixelPalette.cream
        : plan.isOverBudget
            ? PixelPalette.redLight
            : plan.isNearLimit
                ? PixelPalette.sunLight
                : PixelPalette.cream;
    return Semantics(
      button: true,
      label: 'Trip purse $label',
      child: InkWell(
        key: const ValueKey('nav_trail_budget_pill'),
        onTap: () => unawaited(_openTrailBudget(
          navState,
          stopPosition: navState.currentStopNumber,
        )),
        child: Container(
          constraints: const BoxConstraints(
            minWidth: 48,
            minHeight: 48,
            maxWidth: 128,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: bg,
            border: const Border.fromBorderSide(
              BorderSide(color: PixelPalette.ink, width: 2),
            ),
            boxShadow: const [
              BoxShadow(
                color: PixelPalette.ink,
                offset: Offset(3, 3),
                blurRadius: 0,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: PixelType.small(
                context,
                color: PixelPalette.ink,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }

  Widget _squareMapButton({
    required Key key,
    required String label,
    required String semanticLabel,
    required bool isHighlighted,
    bool blinkDim = false,
    required VoidCallback onTap,
  }) {
    final bgColor = !isHighlighted
        ? PixelPalette.cream
        : (blinkDim ? PixelPalette.sunLight : PixelPalette.sun);
    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkWell(
        key: key,
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: bgColor,
            border: const Border.fromBorderSide(
              BorderSide(color: PixelPalette.ink, width: 2),
            ),
            boxShadow: const [
              BoxShadow(
                color: PixelPalette.ink,
                offset: Offset(3, 3),
                blurRadius: 0,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: PixelType.small(
                context,
                color: PixelPalette.ink,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }

  void _openDetours(NavigationState navState, NavigationNotifier notifier) {
    DetourSheet.show(
      context,
      availableDetours: navState.availableDetours,
      selectedDetours: navState.selectedDetours,
      onToggleDetour: notifier.toggleDetour,
      onClear: notifier.clearDetours,
    );
  }
}
