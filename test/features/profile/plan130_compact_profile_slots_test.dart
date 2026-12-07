import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/pixel/generated/designer_art.g.dart';
import 'package:juanderquest_app/core/pixel/pixel_controls.dart';
import 'package:juanderquest_app/core/pixel/pixel_item_slot.dart';
import 'package:juanderquest_app/core/pixel/pixel_text_3d.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/profile/showcase.dart';

void main() {
  testWidgets('PixelItemSlot renders empty silhouette + add pip and filled holder',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.pixel,
        home: Scaffold(
          body: Row(
            children: [
              PixelItemSlot(
                key: const ValueKey('slot_empty'),
                icon: showcaseMedal,
                size: 56,
                filled: false,
                showAddBadge: true,
                onTap: () => tapped = true,
              ),
              const PixelItemSlot(
                key: ValueKey('slot_filled'),
                icon: showcaseMedal,
                size: 56,
                filled: true,
              ),
              const PixelItemSlot(
                key: ValueKey('slot_stone'),
                icon: showcaseMedal,
                size: 48,
                filled: false,
                style: PixelItemSlotStyle.stone,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(PixelIconFit), findsNWidgets(3));
    expect(find.text('+'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('slot_empty')));
    expect(tapped, isTrue);
  });

  testWidgets('compact PixelButton and PixelIconButton keep 48dp tap targets',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.pixel,
        home: Scaffold(
          body: Wrap(
            spacing: 6,
            children: [
              PixelButton(
                key: const ValueKey('btn_compact'),
                label: 'Edit',
                icon: DesignerArt.navSettings,
                compact: true,
                variant: PixelButtonVariant.secondary,
                onPressed: () {},
              ),
              PixelIconButton(
                key: const ValueKey('icon_compact'),
                icon: DesignerArt.spotMarker,
                semanticLabel: 'Saved places',
                compact: true,
                badge: '4',
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );

    final btnSize = tester.getSize(find.byKey(const ValueKey('btn_compact')));
    final iconSize = tester.getSize(find.byKey(const ValueKey('icon_compact')));
    expect(btnSize.height, greaterThanOrEqualTo(48));
    expect(iconSize.height, greaterThanOrEqualTo(48));
    expect(iconSize.width, greaterThanOrEqualTo(48));
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets(
      'ProfileShowcaseSection renders 3 PixelItemSlots and earned badges link',
      (tester) async {
    final showcase = ProfileShowcase.fromJson({
      'bio': 'Exploring Pangasinan.',
      'featured_badges': [
        {'id': 'pangasinan_pioneer', 'title': 'Pangasinan Pioneer'},
      ],
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.pixel,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: ProfileShowcaseSection(
                  showcase: showcase,
                  isMine: true,
                  earnedBadges: 3,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byType(PixelItemSlot), findsNWidgets(3));
    expect(find.byKey(const ValueKey('profile_badges')), findsOneWidget);
    expect(find.text('3 · Case ›'), findsOneWidget);
    expect(find.text('+ Equip'), findsNWidgets(2));
  });
}
