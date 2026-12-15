import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/pixel/generated/pixel_palette.g.dart';
import 'package:juanderquest_app/core/pixel/pixel_box.dart';
import 'package:juanderquest_app/core/pixel/pixel_controls.dart';
import 'package:juanderquest_app/core/pixel/pixel_grid.dart';
import 'package:juanderquest_app/core/pixel/pixel_rpg.dart';
import 'package:juanderquest_app/core/pixel/pixel_surface.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';

Future<void> _pumpWithGrid(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(420, 800),
  double dpr = 1.0,
  double? artPx,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = Size(size.width * dpr, size.height * dpr);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      child: PixelScope(
        settings: PixelSettings(artPx: artPx, reduceMotion: true),
        child: MaterialApp(
          theme: AppTheme.pixel,
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              devicePixelRatio: dpr,
              textScaler: TextScaler.linear(textScale),
              disableAnimations: true,
            ),
            child: Scaffold(body: Center(child: child)),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('Plan 137 WP1 — PixelBoxStyle & PixelPanel foundations', () {
    testWidgets(
        'default vs quiet leading inset differs by 1 art unit across all art sizes',
        (tester) async {
      for (final art in PixelSettings.artSizes) {
        await _pumpWithGrid(
          tester,
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PixelPanel(
                key: ValueKey('default_panel'),
                child: SizedBox(width: 40, height: 20),
              ),
              PixelPanel(
                key: ValueKey('quiet_panel'),
                style: PixelBoxStyle.quiet,
                child: SizedBox(width: 40, height: 20),
              ),
            ],
          ),
          artPx: art,
        );

        final defaultBox =
            tester.getRect(find.byKey(const ValueKey('default_panel')));
        final defaultChild = tester.getRect(
          find.descendant(
            of: find.byKey(const ValueKey('default_panel')),
            matching: find.byType(SizedBox),
          ),
        );
        final quietBox =
            tester.getRect(find.byKey(const ValueKey('quiet_panel')));
        final quietChild = tester.getRect(
          find.descendant(
            of: find.byKey(const ValueKey('quiet_panel')),
            matching: find.byType(SizedBox),
          ),
        );

        final unit = PixelGrid(1.0, art).unit;
        // Default: (1 outline + 1 bevel + 6 sectionPadding) * unit = 8 * unit.
        expect(defaultChild.left - defaultBox.left, closeTo(8 * unit, 0.01),
            reason: 'default inset at artPx=$art');
        // Quiet: (1 outline + 0 bevel + 6 sectionPadding) * unit = 7 * unit.
        expect(quietChild.left - quietBox.left, closeTo(7 * unit, 0.01),
            reason: 'quiet inset at artPx=$art');
        // Right edge: default also adds shadowPx (1 unit); quiet adds 0.
        expect(defaultBox.right - defaultChild.right, closeTo(9 * unit, 0.01));
        expect(quietBox.right - quietChild.right, closeTo(7 * unit, 0.01));
      }
    });

    testWidgets('400 dp breakpoint resolves artPx 1.5 below 400 and 2.0 at 400+',
        (tester) async {
      await _pumpWithGrid(
        tester,
        Builder(
          builder: (ctx) => Text('u=${PixelGrid.of(ctx).unit}'),
        ),
        size: const Size(360, 800),
        dpr: 2.0,
      );
      expect(find.text('u=1.5'), findsOneWidget);

      await _pumpWithGrid(
        tester,
        Builder(
          builder: (ctx) => Text('u=${PixelGrid.of(ctx).unit}'),
        ),
        size: const Size(400, 800),
        dpr: 2.0,
      );
      expect(find.text('u=2.0'), findsOneWidget);
    });

    testWidgets('PixelPanel decouples texture from padding locally',
        (tester) async {
      await _pumpWithGrid(
        tester,
        const PixelPanelTexture(
          strength: 1.0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PixelPanel(
                key: ValueKey('p_default'),
                child: Text('beveled'),
              ),
              PixelPanel(
                key: ValueKey('p_opt_out'),
                textured: false,
                child: Text('beveled_untextured'),
              ),
              PixelPanel(
                key: ValueKey('p_quiet'),
                style: PixelBoxStyle.quiet,
                child: Text('quiet'),
              ),
            ],
          ),
        ),
      );

      PixelBoxPainter painterOf(String key) {
        final cp = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(CustomPaint),
          ),
        );
        return cp.painter! as PixelBoxPainter;
      }

      expect(painterOf('p_default').textured, isTrue);
      expect(painterOf('p_opt_out').textured, isFalse);
      expect(painterOf('p_quiet').textured, isFalse);
    });
  });

  group('Plan 137 WP1 — PixelButton depth, flat press tint, gates & keyboard',
      () {
    testWidgets(
        'primary stays raised with shadowPx=1; ghost and explicit flat style stay flat (shadowPx=0) and stationary',
        (tester) async {
      await _pumpWithGrid(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelButton(
              key: const ValueKey('btn_primary'),
              label: 'Primary',
              variant: PixelButtonVariant.primary,
              onPressed: () {},
            ),
            PixelButton(
              key: const ValueKey('btn_flat_sec'),
              label: 'Secondary flat',
              variant: PixelButtonVariant.secondary,
              style: PixelBoxStyle.quietPaper,
              textColor: PixelPalette.greenDark,
              onPressed: () {},
            ),
            PixelButton(
              key: const ValueKey('btn_ghost'),
              label: 'Ghost',
              variant: PixelButtonVariant.ghost,
              onPressed: () {},
            ),
          ],
        ),
      );

      PixelBoxPainter painterOf(String key) {
        final cp = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(CustomPaint),
          ),
        );
        return cp.painter! as PixelBoxPainter;
      }

      // Primary is raised (shadowPx 1, bevel true).
      expect(painterOf('btn_primary').style.shadowPx, 1);
      expect(painterOf('btn_primary').style.bevel, isTrue);

      // Explicit flat secondary has shadowPx 0, bevel false, ink outline.
      expect(painterOf('btn_flat_sec').style.shadowPx, 0);
      expect(painterOf('btn_flat_sec').style.bevel, isFalse);
      expect(painterOf('btn_flat_sec').style.outline, PixelPalette.ink);

      // Ghost is un-boxed at rest (transparent outline & fill, shadowPx 0).
      expect(painterOf('btn_ghost').style.shadowPx, 0);
      expect(painterOf('btn_ghost').style.bevel, isFalse);
      expect(painterOf('btn_ghost').style.outline, Colors.transparent);
      expect(painterOf('btn_ghost').style.fill, Colors.transparent);

      // Press ghost -> tints to paperDim without shifting (pressed == false).
      final beforeRect = tester.getRect(find.byKey(const ValueKey('btn_ghost')));
      final gesture = await tester.startGesture(beforeRect.center);
      await tester.pump();
      expect(painterOf('btn_ghost').style.fill, PixelPalette.paperDim);
      expect(painterOf('btn_ghost').pressed, isFalse);
      expect(tester.getRect(find.byKey(const ValueKey('btn_ghost'))), beforeRect);

      // Drag out -> cancels press and restores transparent fill.
      await gesture.moveTo(beforeRect.bottomRight + const Offset(80, 80));
      await gesture.up();
      await tester.pump();
      expect(painterOf('btn_ghost').style.fill, Colors.transparent);
    });

    testWidgets(
        'ghost button resolves surface-aware contrast on dark vs light panels',
        (tester) async {
      await _pumpWithGrid(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelSurface(
              dark: false,
              child: PixelButton(
                key: const ValueKey('ghost_light'),
                label: 'Light Ghost',
                variant: PixelButtonVariant.ghost,
                onPressed: () {},
              ),
            ),
            PixelSurface(
              dark: true,
              child: PixelButton(
                key: const ValueKey('ghost_dark'),
                label: 'Dark Ghost',
                variant: PixelButtonVariant.ghost,
                onPressed: () {},
              ),
            ),
          ],
        ),
      );

      final lightText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('ghost_light')),
          matching: find.byType(Text),
        ),
      );
      final darkText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('ghost_dark')),
          matching: find.byType(Text),
        ),
      );
      expect(lightText.style?.color, PixelPalette.ink);
      expect(darkText.style?.color, PixelPalette.cream);
    });

    testWidgets(
        'press, drag cancel, double tap while loading, disabled gate, and keyboard activation',
        (tester) async {
      var taps = 0;
      await _pumpWithGrid(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelButton(
              key: const ValueKey('btn_active'),
              label: 'Go',
              onPressed: () => taps++,
            ),
            PixelButton(
              key: const ValueKey('btn_loading'),
              label: 'Saving',
              loading: true,
              onPressed: () => taps += 10,
            ),
            const PixelButton(
              key: ValueKey('btn_disabled'),
              label: 'Locked',
              onPressed: null,
            ),
          ],
        ),
      );

      // Minimum 48x48 hit target even for short "Go" label.
      final rect = tester.getRect(find.byKey(const ValueKey('btn_active')));
      expect(rect.width, greaterThanOrEqualTo(48));
      expect(rect.height, greaterThanOrEqualTo(48));

      // Drag out cancels tap.
      final g = await tester.startGesture(rect.center);
      await tester.pump();
      await g.moveTo(rect.center + const Offset(100, 100));
      await g.up();
      await tester.pump();
      expect(taps, 0);

      // Normal tap fires once.
      await tester.tap(find.byKey(const ValueKey('btn_active')));
      await tester.pump();
      expect(taps, 1);

      // Tap twice while loading -> blocked.
      await tester.tap(find.byKey(const ValueKey('btn_loading')));
      await tester.tap(find.byKey(const ValueKey('btn_loading')));
      await tester.pump();
      expect(taps, 1);

      // Disabled -> blocked.
      await tester.tap(find.byKey(const ValueKey('btn_disabled')));
      await tester.pump();
      expect(taps, 1);

      // Keyboard activation via Tab + Space fires once.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(taps, 2);
    });
  });

  group('Plan 137 WP1 — PixelChip passive vs tappable & flat PixelSegmented',
      () {
    testWidgets('passive un-boxed chip has no PixelPanel; tappable chip keeps PixelTappableSlot',
        (tester) async {
      var chipTaps = 0;
      await _pumpWithGrid(
        tester,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PixelChip(
              'Passive label',
              key: ValueKey('chip_passive'),
              boxed: false,
            ),
            PixelChip(
              'Tappable chip',
              key: const ValueKey('chip_tappable'),
              onTap: () => chipTaps++,
            ),
          ],
        ),
      );

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('chip_passive')),
          matching: find.byType(PixelPanel),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('chip_tappable')),
          matching: find.byType(PixelTappableSlot),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('chip_tappable')));
      await tester.pump();
      expect(chipTaps, 1);
    });

    testWidgets('flat PixelSegmented exposes selected semantics and itemKeys',
        (tester) async {
      var selected = 0;
      await _pumpWithGrid(
        tester,
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 320,
            child: PixelSegmented(
              flat: true,
              items: const ['My Look', 'My Vouchers'],
              itemKeys: const [
                ValueKey('seg_look'),
                ValueKey('seg_vouchers'),
              ],
              selectedIndex: selected,
              onChanged: (i) => setState(() => selected = i),
            ),
          ),
        ),
      );

      final sem = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.bySemanticsLabel('My Look')),
        matchesSemantics(
          label: 'My Look',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('My Vouchers')),
        matchesSemantics(
          label: 'My Vouchers',
          isButton: true,
          hasSelectedState: true,
          isSelected: false,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('seg_vouchers')));
      await tester.pump();
      expect(selected, 1);
      expect(
        tester.getSemantics(find.bySemanticsLabel('My Vouchers')),
        matchesSemantics(
          label: 'My Vouchers',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
        ),
      );
      sem.dispose();
    });
  });
}
