import 'package:flutter/widgets.dart';

import 'generated/pixel_palette.g.dart';
import 'pixel_grid.dart';
import 'pixel_theme.dart';

abstract final class PixelType {
  static TextStyle _base(
    BuildContext context,
    double size, {
    Color color = PixelPalette.ink,
    bool bold = false,
    FontFeature? feature,
    String font = headerFont,
    double scale = headerScale,
  }) {
    // Owner 2026-11-17: three fonts. PressStart2P for headers, Silkscreen
    // for buttons, chips and tags, Retro Sans for plain text.
    return TextStyle(
      fontFamily: font,
      fontFamilyFallback: PixelFonts.fallback,
      fontSize: size * scale,
      height: font == plainFont ? plainHeight : 1.25,
      color: color,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      // PressStart2P sets its letters far apart; pull them together a little
      // (Plan 126e: -0.02 em, was -0.09 em, which squeezed long names).
      letterSpacing: font == headerFont ? -size * scale * 0.02 : 0,
      fontFeatures: feature == null ? null : [feature],
    );
  }

  static const headerFont = 'PressStart2P';

  /// PressStart2P fills its whole em; this brings it to the same visual
  /// size as the other fonts.
  static const headerScale = 0.78;

  static const labelFont = 'Silkscreen';
  static const plainFont = 'RetroSans';

  /// Retro Sans draws small for its size; this matches its capitals to the
  /// pixel fonts' size scale.
  static const plainScale = 1.55;

  /// Line height for plain text. Plan 126e: 1.3 (was 1.5 / plainScale =
  /// 0.97, which cramped multi-line descriptions).
  static const plainHeight = 1.3;

  static TextStyle display(BuildContext context,
          {Color color = PixelPalette.ink}) =>
      _base(context, 22, color: color, bold: true);

  static TextStyle title(BuildContext context,
          {Color color = PixelPalette.ink}) =>
      _base(context, 17, color: color, bold: true);

  static TextStyle body(BuildContext context,
          {Color color = PixelPalette.ink}) =>
      _base(context, 13, color: color, font: plainFont, scale: plainScale);

  /// Buttons, chips, tags, tabs and bottom-bar labels.
  static TextStyle label(BuildContext context,
          {Color color = PixelPalette.ink}) =>
      _base(context, 13, color: color, font: labelFont, scale: 1);

  static TextStyle labelSmall(BuildContext context,
          {Color color = PixelPalette.ink}) =>
      _base(context, 11, color: color, font: labelFont, scale: 1);

  static TextStyle small(BuildContext context,
          {Color color = PixelPalette.ink}) =>
      _base(context, 11.5, color: color, font: plainFont, scale: plainScale);

  static TextStyle numbers(BuildContext context,
          {Color color = PixelPalette.ink}) =>
      _base(
        context,
        13,
        color: color,
        bold: true,
        feature: const FontFeature.tabularFigures(),
        font: plainFont,
        scale: plainScale,
      );
}

class ShadowText extends StatelessWidget {
  const ShadowText(
    this.text, {
    super.key,
    required this.style,
    this.shadow,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  });

  final String text;
  final TextStyle style;
  final Color? shadow;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;

  @override
  Widget build(BuildContext context) {
    final base = style.color ?? PixelPalette.ink;
    final explicit = shadow;
    final automatic = base.computeLuminance() > 0.4 ? PixelPalette.ink : null;
    final color = explicit ?? automatic;
    final resolved = color == null
        ? style
        : style.copyWith(
            shadows: [
              Shadow(
                color: color,
                offset: Offset(
                    PixelGrid.of(context).unit, PixelGrid.of(context).unit),
              ),
            ],
          );
    return Text(
      text,
      style: resolved,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
    );
  }
}

/// Helper for readable pixel text with optional color tokens like
/// `{gold:+40 mJDQ}` or `{green:Patar Beach}`.
class PixelText extends StatelessWidget {
  const PixelText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : isRich = false;

  const PixelText.rich(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  }) : isRich = true;

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final bool isRich;

  static Color tokenColor(String token,
      [Color defaultColor = PixelPalette.ink]) {
    return switch (token.toLowerCase()) {
      'gold' => PixelPalette.gold,
      'green' => PixelPalette.greenBright,
      'blue' => PixelPalette.blueMid,
      'red' => PixelPalette.red,
      'grey' || 'gray' => PixelPalette.stone,
      'sun' => PixelPalette.sun,
      'paper' => PixelPalette.paper,
      'paperdim' => PixelPalette.paperDim,
      'white' => PixelPalette.white,
      'slate' => PixelPalette.slate,
      'mist' => PixelPalette.mist,
      'amber' => PixelPalette.amber,
      'alert' => PixelPalette.alert,
      _ => defaultColor,
    };
  }

  static List<InlineSpan> parseSpans(String text, TextStyle baseStyle) {
    final spans = <InlineSpan>[];
    final regex = RegExp(r'\{([a-zA-Z0-9]+):([^\}]+)\}');
    var lastIndex = 0;
    for (final match in regex.allMatches(text)) {
      if (match.start > lastIndex) {
        spans.add(TextSpan(
          text: text.substring(lastIndex, match.start),
          style: baseStyle,
        ));
      }
      final token = match.group(1)!;
      final content = match.group(2)!;
      final color = tokenColor(token, baseStyle.color ?? PixelPalette.ink);
      spans.add(TextSpan(
        text: content,
        style: baseStyle.copyWith(color: color),
      ));
      lastIndex = match.end;
    }
    if (lastIndex < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastIndex),
        style: baseStyle,
      ));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = style ?? PixelType.body(context);
    if (!isRich || !text.contains('{')) {
      return Text(
        text,
        style: baseStyle,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        softWrap: softWrap,
      );
    }
    return Text.rich(
      TextSpan(children: parseSpans(text, baseStyle)),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
    );
  }
}

/// Scoreboard-style label: value stat row (Hypixel style).
class PixelStatRow extends StatelessWidget {
  const PixelStatRow(
    this.label,
    this.value, {
    super.key,
    this.labelColor,
    this.valueColor,
    this.style,
    this.trailing,
  });

  final String label;
  final String value;
  final Color? labelColor;
  final Color? valueColor;
  final TextStyle? style;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final base = style ?? PixelType.body(context);
    final lColor = labelColor ?? PixelPalette.stone;
    final vColor = valueColor ?? PixelPalette.sun;
    final separator = label.endsWith(':') ? ' ' : ': ';
    final content = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label$separator',
            style: base.copyWith(color: lColor),
          ),
          TextSpan(
            text: value,
            style: base.copyWith(
              color: vColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    if (trailing == null) return content;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: content),
        trailing!,
      ],
    );
  }
}
