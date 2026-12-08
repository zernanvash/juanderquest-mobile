import '../../../core/pixel/pixel_art.dart';
import '../../merchant/suki/suki_badge_art.dart';
import '../../navigation/widgets/nav_pixel_art.dart';
import '../models/trail_budget.dart';

/// Plan 132: small pixel icons for the trip purse.
abstract final class TrailBudgetArt {
  static const purse = PixelArt('budget_purse', [
    '..0000..',
    '.0mmmm0.',
    '00000000',
    '0nnnnnn0',
    '0nnhhnn0',
    '0nnhhnn0',
    '0nnnnnn0',
    '.000000.',
  ]);

  static const bowl = PixelArt('budget_bowl', [
    '..j.j...',
    '...j.j..',
    '........',
    '00000000',
    '0hhhhhh0',
    '.0hhhh0.',
    '..0000..',
    '.000000.',
  ]);

  static const ticket = PixelArt('budget_ticket', [
    '........',
    '00000000',
    '0ssssss0',
    '.0sjjs0.',
    '.0sjjs0.',
    '0ssssss0',
    '00000000',
    '........',
  ]);

  static const star = PixelArt('budget_star', [
    '...00...',
    '...0h0..',
    '0000hh00',
    '0hhhhhh0',
    '.0hhhh0.',
    '.0h00h0.',
    '0h0..0h0',
    '00....00',
  ]);

  static PixelArt forCategory(BudgetCategory category) => switch (category) {
        BudgetCategory.transport => NavPixelArt.modeCar,
        BudgetCategory.food => bowl,
        BudgetCategory.entrance => ticket,
        BudgetCategory.activities => star,
        BudgetCategory.pasalubong => SukiBadgeArt.gift,
        BudgetCategory.other => NavPixelArt.coin,
      };
}
