import 'dart:math' as math;

import '../models/trail_budget.dart';

/// Plan 132: a rough peso estimate for a trail trip, from its distance,
/// duration and stop categories. Pure and deterministic. These are typical
/// Philippine day-trip rates, never real prices: the UI labels them
/// "Est. ~₱X".
class TrailBudgetEstimator {
  const TrailBudgetEstimator._();

  /// Fallback shares when the trail gives nothing to go on.
  static const Map<BudgetCategory, int> _fallbackPercent = {
    BudgetCategory.transport: 25,
    BudgetCategory.food: 30,
    BudgetCategory.entrance: 15,
    BudgetCategory.activities: 15,
    BudgetCategory.pasalubong: 10,
    BudgetCategory.other: 5,
  };

  static int _roundTo(int value, int step) =>
      step <= 1 ? value : ((value / step).round() * step);

  /// Baseline estimate per category. With [targetTotalPhp], the same shares
  /// are scaled so the categories add up to exactly that total.
  static Map<BudgetCategory, int> estimate({
    required double totalKm,
    required int totalMinutes,
    List<String> stopCategories = const [],
    int travelersCount = 1,
    int? targetTotalPhp,
  }) {
    final people = travelersCount.clamp(1, kMaxTravelers);
    final km = totalKm.isFinite && totalKm > 0 ? totalKm : 0.0;
    final minutes = totalMinutes > 0 ? totalMinutes : 0;

    int count(bool Function(String) test) =>
        stopCategories.where((c) => test(c)).length;
    final foodStops = count((c) => c == 'eat_drink');
    final scenicStops =
        count((c) => c == 'nature_outdoors' || c == 'culture_heritage');
    final activityStops = count((c) => c == 'activities_wellness');
    final shopStops = count((c) => c == 'shopping_local');

    final vehicles = people <= 4 ? 1 : (people / 4).ceil();
    final transport =
        math.max(150, _roundTo((km * 12).round(), 50)) * vehicles;
    final meals = [foodStops, (minutes / 180).ceil(), 1]
        .reduce((a, b) => a > b ? a : b);
    final food = meals * 250 * people;
    final entrance = stopCategories.isEmpty
        ? 100 * people
        : scenicStops * 100 * people;
    final activities = activityStops * 250 * people;
    final pasalubong = (shopStops > 0 ? shopStops * 250 : 150) * people;
    final subtotal = transport + food + entrance + activities + pasalubong;
    final other = _roundTo((subtotal * 0.10).round(), 50);

    final raw = <BudgetCategory, int>{
      BudgetCategory.transport: transport,
      BudgetCategory.food: food,
      BudgetCategory.entrance: entrance,
      BudgetCategory.activities: activities,
      BudgetCategory.pasalubong: pasalubong,
      BudgetCategory.other: other,
    };
    if (targetTotalPhp == null) return raw;
    return split(targetTotalPhp, raw);
  }

  /// Splits [targetTotalPhp] across categories in proportion to [weights];
  /// the result always adds up to exactly [targetTotalPhp].
  static Map<BudgetCategory, int> split(
    int targetTotalPhp,
    Map<BudgetCategory, int> weights,
  ) {
    final int target = targetTotalPhp.clamp(0, kMaxBudgetPhp).toInt();
    var w = {
      for (final c in BudgetCategory.values)
        c: (weights[c] ?? 0) < 0 ? 0 : (weights[c] ?? 0),
    };
    var weightSum = w.values.fold<int>(0, (a, b) => a + b);
    if (weightSum == 0) {
      w = Map.of(_fallbackPercent);
      weightSum = 100;
    }
    final step = target < 100 ? 1 : 10;
    final result = {
      for (final c in BudgetCategory.values)
        c: _roundTo(((w[c]! / weightSum) * target).round(), step),
    };
    // Put the rounding difference on the biggest categories first, never
    // below zero, so the total is exact.
    var delta = target - result.values.fold<int>(0, (a, b) => a + b);
    final byWeight = BudgetCategory.values.toList()
      ..sort((a, b) => w[b]!.compareTo(w[a]!));
    for (final c in byWeight) {
      if (delta == 0) break;
      final next = result[c]! + delta;
      if (next >= 0) {
        result[c] = next;
        delta = 0;
      } else {
        delta = next;
        result[c] = 0;
      }
    }
    return result;
  }

  static int total(Map<BudgetCategory, int> allocations) =>
      allocations.values.fold<int>(0, (a, b) => a + b);
}
