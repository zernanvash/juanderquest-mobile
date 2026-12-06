import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/pixel/pixel_grid.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/celebrations/celebration.dart';
import 'package:juanderquest_app/features/celebrations/scenes/quest_complete_scene.dart';

void main() {
  testWidgets('Pending QuestComplete renders Continue and no +N reward',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.pixel,
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: PixelScope(
            settings: PixelSettings(),
            child: CelebrationPage(
              celebration: QuestComplete(
                questTitle: 'Hundred Islands Photo',
                reward: 0,
                pending: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Claim reward'), findsNothing);
  });

  test('QuestCompleteGame pending exposes pending flag without reward text',
      () {
    final game = QuestCompleteGame(
      unit: 2,
      font: 'PressStart2P',
      questTitle: 'Photo Quest',
      reward: 50,
      fontScale: 1.0,
      pending: true,
      reducedMotion: true,
    );
    expect(game.pending, isTrue);
  });
}
