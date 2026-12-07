import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/pixel/pixel_feedback.dart';
import 'package:juanderquest_app/core/pixel/pixel_text_3d.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';

void main() {
  for (final size in const [Size(28, 28), Size(56, 56), Size(320, 120)]) {
    testWidgets(
        'PixelPhotoPlaceholder fills ${size.width}x${size.height} with a '
        'silhouette camera', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.pixel,
        home: Center(
          child: SizedBox.fromSize(
            size: size,
            child: const PixelPhotoPlaceholder(),
          ),
        ),
      ));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(PixelPhotoPlaceholder)),
        size,
      );
      final icon = tester.widget<PixelIconFit>(find.byType(PixelIconFit));
      expect(icon.silhouette, isTrue);
      expect(icon.art, same(pixelPhotoCameraArt));
      // The icon never takes more than 60% of the smaller side.
      expect(icon.box, lessThanOrEqualTo(size.shortestSide * 0.6 + 0.001));
      expect(find.bySemanticsLabel('No photo'), findsOneWidget);
    });
  }
}
