import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_background.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_nav.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/theme/app_theme.dart';
import '../core/world_ar.dart';
import '../games/ar_game_factory.dart';
import '../games/ar_minigame.dart';
import '../games/ar_minigame_host.dart';
import '../widgets/world_ar_view.dart';

/// Plan 127 WP-5: Laro ng Lahi practice arcade (`/arcade`).
/// Lists every playable mini-game from [arGameInfo] with no quest, no GPS gate,
/// and no backend reward call. Best scores are stored locally.
class ArcadeScreen extends StatefulWidget {
  const ArcadeScreen({super.key});

  static const _storage = FlutterSecureStorage();
  static const List<String> playableGameIds = [
    'tumbang_preso',
    'shooting_hoop',
    'pana',
    'pabitin_palayok',
    'sipa',
  ];

  static String bestScoreKey(String gameId) => 'arcade_best_$gameId';

  static bool isBetterScore(String gameId, int nextScore, int? currentBest) {
    if (nextScore <= 0) return false;
    if (currentBest == null) return true;
    if (gameId == 'pabitin_palayok') return nextScore < currentBest;
    return nextScore > currentBest;
  }

  static String formatBestScore(String gameId, int best) {
    if (gameId == 'pabitin_palayok') {
      return 'Best: ${(best / 1000).toStringAsFixed(1)}s';
    }
    return 'Best: $best';
  }

  @override
  State<ArcadeScreen> createState() => _ArcadeScreenState();
}

class _ArcadeScreenState extends State<ArcadeScreen> {
  final Map<String, int> _bestScores = {};

  @override
  void initState() {
    super.initState();
    unawaited(_loadBestScores());
  }

  Future<void> _loadBestScores() async {
    final loaded = <String, int>{};
    for (final id in ArcadeScreen.playableGameIds) {
      try {
        final raw = await ArcadeScreen._storage
            .read(key: ArcadeScreen.bestScoreKey(id));
        final parsed = raw == null ? null : int.tryParse(raw);
        if (parsed != null) loaded[id] = parsed;
      } catch (_) {
        // Ignore storage errors in unsupported/test environments.
      }
    }
    if (!mounted) return;
    setState(() {
      _bestScores
        ..clear()
        ..addAll(loaded);
    });
  }

  Future<void> _recordScore(String gameId, int score) async {
    final current = _bestScores[gameId];
    if (!ArcadeScreen.isBetterScore(gameId, score, current)) return;
    setState(() => _bestScores[gameId] = score);
    try {
      await ArcadeScreen._storage.write(
        key: ArcadeScreen.bestScoreKey(gameId),
        value: '$score',
      );
    } catch (_) {
      // Ignore storage errors in unsupported/test environments.
    }
  }

  Future<void> _openGame(String gameId) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ArcadePlayScreen(
          gameId: gameId,
          bestScore: _bestScores[gameId],
          onScoreRecorded: (score) => _recordScore(gameId, score),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          return Scaffold(
            backgroundColor: PixelPalette.paper,
            body: DitherBackground(
              top: PixelPalette.paper,
              bottom: PixelPalette.parchment,
              child: Column(
                children: [
                  PixelAppBar(
                    title: 'Practice games',
                    onBack:
                        canPop ? () => Navigator.of(context).maybePop() : null,
                  ),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        grid.gutter,
                        grid.px(3),
                        grid.gutter,
                        grid.px(5) + MediaQuery.paddingOf(context).bottom,
                      ),
                      children: [
                        PixelPanel(
                          style: PixelBoxStyle.slot,
                          child: Text(
                            'Play Laro ng Lahi AR games anytime. Practice: no points.',
                            style: PixelType.small(context,
                                color: PixelPalette.slate),
                          ),
                        ),
                        SizedBox(height: grid.px(3)),
                        for (final id in ArcadeScreen.playableGameIds) ...[
                          _ArcadeGameCard(
                            gameId: id,
                            bestScore: _bestScores[id],
                            onPlay: () => _openGame(id),
                          ),
                          SizedBox(height: grid.px(2)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ArcadeGameCard extends StatelessWidget {
  const _ArcadeGameCard({
    required this.gameId,
    required this.bestScore,
    required this.onPlay,
  });

  final String gameId;
  final int? bestScore;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final info = arGameInfo[gameId]!;
    return PixelPanel(
      key: ValueKey('arcade_card_$gameId'),
      style: PixelBoxStyle.parchment,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ArcadeGameThumb(gameId: gameId),
              SizedBox(width: grid.px(2)),
              Expanded(
                child: Wrap(
                  spacing: grid.px(2),
                  runSpacing: grid.px(1),
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(info.name, style: PixelType.title(context)),
                    if (bestScore != null)
                      PixelChip(
                        ArcadeScreen.formatBestScore(gameId, bestScore!),
                        key: ValueKey('arcade_best_$gameId'),
                        style: PixelBoxStyle.gold,
                        textColor: PixelPalette.ink,
                      ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: grid.px(1)),
          Text(
            info.rule,
            style: PixelType.small(context, color: PixelPalette.slate),
          ),
          SizedBox(height: grid.px(2)),
          Wrap(
            spacing: grid.px(2),
            runSpacing: grid.px(1),
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PixelChip(
                '${info.metres.toStringAsFixed(info.metres.truncateToDouble() == info.metres ? 0 : 1)} m',
                style: PixelBoxStyle.slot,
                textColor: PixelPalette.ink,
              ),
              PixelButton(
                key: ValueKey('arcade_play_$gameId'),
                label: 'Play',
                onPressed: onPlay,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Plan 131 D.3: the game's own AR sprite (first frame) as a card thumbnail.
class _ArcadeGameThumb extends StatelessWidget {
  const _ArcadeGameThumb({required this.gameId});

  final String gameId;

  /// Sprite file and frame count in `assets/ar_sprites` per game.
  static const _sprites = <String, (String, int)>{
    'tumbang_preso': ('lata_stand.png', 1),
    'shooting_hoop': ('hoop.png', 1),
    'pana': ('bilao_target.png', 1),
    'pabitin_palayok': ('palayok_whole.png', 1),
    'sipa': ('sipa.png', 4),
  };

  @override
  Widget build(BuildContext context) {
    final sprite = _sprites[gameId];
    return PixelPanel(
      key: ValueKey('arcade_thumb_$gameId'),
      style: PixelBoxStyle.slot,
      padding: 1,
      child: SizedBox.square(
        dimension: 40,
        child: sprite == null
            ? const SizedBox.shrink()
            : ClipRect(
                child: Image.asset(
                  'assets/ar_sprites/${sprite.$1}',
                  // A strip: fill the height and show the first frame.
                  fit: sprite.$2 > 1 ? BoxFit.fitHeight : BoxFit.contain,
                  alignment:
                      sprite.$2 > 1 ? Alignment.centerLeft : Alignment.center,
                  filterQuality: FilterQuality.none,
                  excludeFromSemantics: true,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
      ),
    );
  }
}

class ArcadePlayScreen extends StatefulWidget {
  const ArcadePlayScreen({
    super.key,
    required this.gameId,
    this.bestScore,
    this.onScoreRecorded,
  });

  final String gameId;
  final int? bestScore;
  final ValueChanged<int>? onScoreRecorded;

  @override
  State<ArcadePlayScreen> createState() => _ArcadePlayScreenState();
}

class _ArcadePlayScreenState extends State<ArcadePlayScreen> {
  late final ArMiniGame _game =
      createArGame(widget.gameId, DateTime.now().millisecondsSinceEpoch)!;
  WorldArSession? _world;
  bool _ready = false;
  String? _error;
  int? _lastScore;
  int? _bestScore;

  @override
  void initState() {
    super.initState();
    _bestScore = widget.bestScore;
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    unawaited(_start());
  }

  Future<void> _start() async {
    if (!(await Permission.camera.request()).isGranted) {
      if (mounted) {
        setState(() => _error = 'Camera permission is needed.');
      }
      return;
    }
    final ar = await WorldArSupport.check();
    if (!mounted) return;
    if (ar != WorldArAvailability.installed) {
      setState(() => _error = 'ARCore is not available on this phone ($ar).');
      return;
    }
    setState(() => _ready = true);
  }

  void _onOver(ArMiniGame game) {
    final score = game.boardScore;
    setState(() {
      _lastScore = score;
      if (ArcadeScreen.isBetterScore(widget.gameId, score, _bestScore)) {
        _bestScore = score;
      }
    });
    widget.onScoreRecorded?.call(score);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(const []);
    _world?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = arGameInfo[widget.gameId];
    return Theme(
      data: AppTheme.pixel,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: _error != null
            ? Column(
                children: [
                  PixelAppBar(
                    title: info?.name ?? 'Practice',
                    onBack: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: PixelPanel(
                          style: PixelBoxStyle.parchment,
                          child: Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: PixelType.body(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : !_ready
                ? const Center(child: PixelLoader(label: 'Starting AR'))
                : Stack(
                    children: [
                      Positioned.fill(
                        child: WorldArView(
                          onCreated: (id) =>
                              setState(() => _world = WorldArSession(id)),
                        ),
                      ),
                      Positioned.fill(
                        child: ArMiniGameHost(
                          game: _game,
                          session: _world,
                          onOver: _onOver,
                          endExtra: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_lastScore != null)
                                Text(
                                  'Score: $_lastScore',
                                  style: PixelType.body(
                                    context,
                                    color: PixelPalette.white,
                                  ),
                                ),
                              if (_bestScore != null)
                                Text(
                                  ArcadeScreen.formatBestScore(
                                      widget.gameId, _bestScore!),
                                  style: PixelType.small(
                                    context,
                                    color: PixelPalette.sun,
                                  ),
                                ),
                              Text(
                                'Practice: no points',
                                style: PixelType.small(
                                  context,
                                  color: PixelPalette.paperDim,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
