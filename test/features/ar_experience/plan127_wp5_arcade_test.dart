import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/pixel/pixel_grid.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/ar_experience/games/ar_game_factory.dart';
import 'package:juanderquest_app/features/ar_experience/screens/arcade_screen.dart';

void main() {
  testWidgets('ArcadeScreen lists all playable AR mini-games from ar_game_factory',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.pixel,
        home: const PixelScope(
          settings: PixelSettings(),
          child: ArcadeScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('Practice: no points'), findsOneWidget);

    for (final id in ArcadeScreen.playableGameIds) {
      final info = arGameInfo[id]!;
      await tester.scrollUntilVisible(
        find.text(info.name),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(info.name), findsOneWidget);
    }
  });

  test('ArcadeScreen.isBetterScore ranks higher scores except lower-ms palayok',
      () {
    expect(ArcadeScreen.isBetterScore('tumbang_preso', 0, null), isFalse);
    expect(ArcadeScreen.isBetterScore('tumbang_preso', 4, null), isTrue);
    expect(ArcadeScreen.isBetterScore('tumbang_preso', 6, 4), isTrue);
    expect(ArcadeScreen.isBetterScore('tumbang_preso', 3, 4), isFalse);

    expect(ArcadeScreen.isBetterScore('pabitin_palayok', 4200, null), isTrue);
    expect(ArcadeScreen.isBetterScore('pabitin_palayok', 3500, 4200), isTrue);
    expect(ArcadeScreen.isBetterScore('pabitin_palayok', 5000, 4200), isFalse);
  });
}
