import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Plays a local JuanLog MP4 clip full-bleed (`BoxFit.cover`) with clean
/// play/pause, volume, looping, and end-of-clip completion callbacks.
///
/// Falls back to [fallback] during `flutter test` or if the file is missing or
/// cannot be decoded, so widget tests never need native video codecs.
class VlogClipPlayer extends StatefulWidget {
  const VlogClipPlayer({
    super.key,
    required this.filePath,
    this.playing = true,
    this.looping = false,
    this.volume = 1.0,
    this.onCompleted,
    this.fallback,
  });

  final String filePath;
  final bool playing;
  final bool looping;
  final double volume;
  final VoidCallback? onCompleted;
  final Widget? fallback;

  @override
  State<VlogClipPlayer> createState() => _VlogClipPlayerState();
}

class _VlogClipPlayerState extends State<VlogClipPlayer> {
  static final bool _inTest =
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  VideoPlayerController? _controller;
  bool _ready = false;
  bool _failed = false;
  bool _completedFired = false;

  @override
  void initState() {
    super.initState();
    unawaited(_openController());
  }

  @override
  void didUpdateWidget(covariant VlogClipPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filePath != widget.filePath) {
      unawaited(_openController());
      return;
    }
    final ctrl = _controller;
    if (ctrl == null || !_ready) return;
    if (oldWidget.looping != widget.looping) {
      unawaited(ctrl.setLooping(widget.looping));
    }
    if (oldWidget.volume != widget.volume) {
      unawaited(ctrl.setVolume(widget.volume.clamp(0.0, 1.0)));
    }
    if (oldWidget.playing != widget.playing) {
      if (widget.playing) {
        _completedFired = false;
        unawaited(ctrl.play());
      } else {
        unawaited(ctrl.pause());
      }
    }
  }

  Future<void> _openController() async {
    await _disposeController();
    _completedFired = false;
    if (mounted) {
      setState(() {
        _ready = false;
        _failed = false;
      });
    }
    if (_inTest || kIsWeb) return;
    final file = File(widget.filePath);
    if (widget.filePath.isEmpty || !file.existsSync()) {
      if (mounted) setState(() => _failed = true);
      return;
    }

    final ctrl = VideoPlayerController.file(file);
    _controller = ctrl;
    try {
      await ctrl.initialize();
      if (!mounted || _controller != ctrl) {
        await ctrl.dispose();
        return;
      }
      await ctrl.setLooping(widget.looping);
      await ctrl.setVolume(widget.volume.clamp(0.0, 1.0));
      ctrl.addListener(_onTick);
      if (widget.playing) {
        await ctrl.play();
      }
      if (mounted && _controller == ctrl) {
        setState(() => _ready = true);
      }
    } catch (_) {
      if (_controller == ctrl) _controller = null;
      try {
        await ctrl.dispose();
      } catch (_) {}
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onTick() {
    final ctrl = _controller;
    if (ctrl == null || !_ready || widget.looping || _completedFired) return;
    final v = ctrl.value;
    if (!v.isInitialized) return;
    final dur = v.duration;
    if (dur <= Duration.zero) return;
    final nearEnd =
        v.position >= dur - const Duration(milliseconds: 120) && !v.isPlaying;
    if (nearEnd || v.isCompleted) {
      _completedFired = true;
      widget.onCompleted?.call();
    }
  }

  Future<void> _disposeController() async {
    final old = _controller;
    _controller = null;
    if (old != null) {
      old.removeListener(_onTick);
      try {
        await old.dispose();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    unawaited(_disposeController());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    if (_failed || !_ready || ctrl == null || !ctrl.value.isInitialized) {
      return widget.fallback ?? const ColoredBox(color: Colors.black);
    }
    final size = ctrl.value.size;
    final w = size.width > 0 ? size.width : 720.0;
    final h = size.height > 0 ? size.height : 1280.0;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: w,
          height: h,
          child: VideoPlayer(ctrl),
        ),
      ),
    );
  }
}
