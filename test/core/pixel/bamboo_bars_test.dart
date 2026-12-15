import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/pixel/generated/designer_art.g.dart';
import 'package:juanderquest_app/core/pixel/pixel_box.dart';
import 'package:juanderquest_app/core/pixel/pixel_frame.dart';
import 'package:juanderquest_app/core/pixel/pixel_nav.dart';

void main() {
  test('the single navigation rail matches its declared native size', () {
    final png =
        File(PixelFrameStrip.asset).readAsBytesSync().buffer.asByteData();
    expect(png.getUint32(16), PixelFrameStrip.width);
    expect(png.getUint32(20), PixelFrameStrip.height);
  });

  for (final (width, density) in [
    (320.0, 1.0),
    (375.0, 2.625),
    (412.0, 3.0),
    (915.0, 2.0),
    (1366.0, 1.5),
  ]) {
    testWidgets('centered crops and Menu at $width dp / $density DPR',
        (tester) async {
      tester.view.devicePixelRatio = density;
      tester.view.physicalSize = Size(width * density, 400 * density);
      addTearDown(tester.view.reset);
      var opened = false;
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 400),
            devicePixelRatio: density,
            padding: const EdgeInsets.only(bottom: 24),
            disableAnimations: true,
          ),
          child: Material(
            child: Column(children: [
              const PixelAppBar(title: 'Shop', isTab: true),
              const Spacer(),
              PixelHotbar(
                index: 2,
                items: const [
                  PixelHotbarItem(label: 'Home', icon: DesignerArt.navHome),
                  PixelHotbarItem(
                      label: 'Explore', icon: DesignerArt.navExplore),
                  PixelHotbarItem(label: 'Shop', icon: DesignerArt.navShop),
                  PixelHotbarItem(
                      label: 'Profile', icon: DesignerArt.navProfile),
                ],
                center: PixelMenuButton(
                    open: false, onPressed: () => opened = true),
                onTap: (_) => fail('wrong target'),
              ),
            ]),
          ),
        ),
      ));
      await tester.pump();
      for (final key in ['pixel_app_bar_border', 'pixel_hotbar_border']) {
        final strip = find.byKey(ValueKey(key));
        final clip = tester.getRect(strip);
        final art = find.descendant(of: strip, matching: find.byType(Image));
        final sprite = tester.getRect(art);
        expect(tester.widget<Image>(art).filterQuality, FilterQuality.none);
        expect(clip.width, closeTo(width, 0.01));
        expect(clip.height * density, closeTo(18 * density.round(), 0.01));
        expect(sprite.width * density, closeTo(4096 * density.round(), 0.01));
        expect(sprite.center.dx, closeTo(clip.center.dx, 0.01));
        expect(sprite.left, lessThan(clip.left));
        expect(sprite.right, greaterThan(clip.right));
      }
      final bar = tester.getRect(find.byType(PixelHotbar));
      final center = Offset(width / 2, bar.center.dy - 12);
      final face = find.descendant(
          of: find.byType(PixelMenuButton), matching: find.byType(PixelPanel));
      expect(tester.getCenter(face), within(distance: 0.01, from: center));
      expect(tester.getCenter(find.byKey(const ValueKey('hotbar_menu_button'))),
          within(distance: 0.01, from: center));
      await tester.tapAt(center);
      await tester.pump();
      expect(opened, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
