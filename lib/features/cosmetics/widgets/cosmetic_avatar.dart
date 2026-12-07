import 'package:flutter/material.dart';

import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_background.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../spots/models/spot_model.dart';

/// The picture to show for an account's `avatar_url`, or null for the
/// initial-letter fallback. Uploaded pictures are root-relative
/// (`/api/v1/uploads/...`, v0.3.10) and resolve against the API origin; the
/// default DiceBear SVGs cannot be drawn by Image.network.
String? resolveAvatarUrl(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return null;
  final path = Uri.tryParse(value)?.path ?? value;
  if (path.endsWith('.svg') || path.endsWith('/svg')) return null;
  if (value.startsWith('http://') || value.startsWith('https://')) {
    return value;
  }
  if (!value.startsWith('/')) return null;
  return SpotModel.resolveImageUrl(value);
}

class CosmeticAvatar extends StatelessWidget {
  const CosmeticAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.frame,
    this.size = 48,
  });

  final String name;
  final String? imageUrl;
  final Map<String, dynamic>? frame;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = ((frame?['colors'] as List?) ?? ['#ffd166']).map((v) {
      try {
        return Color(int.parse(v.toString().replaceFirst('#', '0xff')));
      } catch (_) {
        return PixelPalette.sun;
      }
    }).toList();
    final width = ((frame?['width'] as num?) ?? 0).toDouble();
    final ringWidth = width > 0 ? width.clamp(2.5, 5.0) : 3.0;
    final hasGradient = width > 0 && colors.length >= 2;
    final solidRing = width > 0 ? colors.first : PixelPalette.sun;
    final url = resolveAvatarUrl(imageUrl);

    return Container(
      width: size + ringWidth * 2 + 3.0,
      height: size + ringWidth * 2 + 3.0,
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: PixelPalette.ink,
        boxShadow: width > 0 && colors.length > 1
            ? [
                BoxShadow(
                  color: colors[1].withValues(alpha: 0.45),
                  blurRadius: 4,
                  spreadRadius: 1,
                )
              ]
            : null,
      ),
      child: Container(
        padding: EdgeInsets.all(ringWidth),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: hasGradient ? null : solidRing,
          gradient: hasGradient
              ? SweepGradient(colors: [...colors, colors.first])
              : null,
        ),
        child: ClipOval(
          child: url != null
              ? Image.network(
                  url,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  errorBuilder: (context, _, ___) => _fallback(context),
                )
              : _fallback(context),
        ),
      ),
    );
  }

  Widget _fallback(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: DitherBackground(
          top: PixelPalette.greenMid,
          bottom: PixelPalette.green,
          child: Center(
            child: Text(
              name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
              style: PixelType.title(context, color: PixelPalette.paper),
            ),
          ),
        ),
      );
}
