import 'package:flutter/material.dart';

import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../models/vlog_manifest.dart';

/// Plan 130 WP-1: asks before a vlog or clip is removed from this phone.
/// Returns true only when the traveler taps DELETE.
Future<bool> confirmVlogDelete(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'DELETE',
}) async {
  final ok = await showPixelDialog<bool>(
    context: context,
    title: title,
    message: message,
    actions: [
      Builder(
        builder: (dialogContext) => PixelButton(
          key: const ValueKey('vlog_delete_cancel'),
          label: 'CANCEL',
          variant: PixelButtonVariant.secondary,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
      ),
      Builder(
        builder: (dialogContext) => PixelButton(
          key: const ValueKey('vlog_delete_confirm'),
          label: confirmLabel,
          variant: PixelButtonVariant.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ),
    ],
  );
  return ok == true;
}

/// "1 CLIP" / "3 CLIPS".
String vlogClipCount(int n) => '$n ${n == 1 ? 'CLIP' : 'CLIPS'}';

/// Confirmation text for deleting a whole vlog.
String vlogDeleteMessage(TrailVlogManifest m) =>
    "Delete '${m.trailTitle}'? This removes ${m.totalClips == 1 ? 'its 1 clip' : 'all ${m.totalClips} clips'} "
    'and any saved MP4 from this phone. Videos already saved to your Gallery stay.';
