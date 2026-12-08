import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/trail/models/trail_models.dart';
import 'package:juanderquest_app/features/trail_budget/models/trail_budget.dart';
import 'package:juanderquest_app/features/trail_budget/services/trail_budget_estimator.dart';
import 'package:juanderquest_app/features/trail_budget/services/trail_budget_vault.dart';
import 'package:juanderquest_app/features/trail_budget/widgets/trail_budget_sheet.dart';

TrailStop _stop(int position, String name, String category) => TrailStop(
      position: position,
      spotId: 'spot-$position',
      name: name,
      municipality: 'Bolinao',
      category: category,
      lat: 16.3,
      lng: 119.8,
      narration: '',
      arriveOffsetMin: 0,
      dwellMin: 30,
      legMinutes: 20,
      legKm: 10,
      checkinRadiusM: 100,
    );

final _stops = [
  _stop(1, 'Bolinao Falls', 'nature_outdoors'),
  _stop(2, 'Kubo Eatery', 'eat_drink'),
  _stop(3, 'St. James Church', 'culture_heritage'),
];

/// In-memory vault so widget tests never touch the file system.
class _MemoryVault extends TrailBudgetVault {
  final Map<String, TrailBudgetPlan> store = {};

  @override
  Future<TrailBudgetPlan?> loadBudget(String trailId) async => store[trailId];

  @override
  Future<void> saveBudget(TrailBudgetPlan plan) async =>
      store[plan.trailId] = plan;

  @override
  Future<Map<String, TrailBudgetPlan>> loadAllBudgets() async =>
      Map.of(store);
}

void main() {
  group('formatPhp', () {
    test('formats whole pesos with separators', () {
      expect(formatPhp(0), '₱0');
      expect(formatPhp(1250), '₱1,250');
      expect(formatPhp(1234567), '₱1,234,567');
      expect(formatPhp(-200), '-₱200');
    });
  });

  group('TrailBudgetEstimator', () {
    test('multi-stop trail gives sensible non-zero shares', () {
      final est = TrailBudgetEstimator.estimate(
        totalKm: 45,
        totalMinutes: 300,
        stopCategories: const [
          'eat_drink',
          'nature_outdoors',
          'culture_heritage',
        ],
      );
      expect(est[BudgetCategory.transport], 550); // 45 km * 12 → 540 → 550
      expect(est[BudgetCategory.food], 500); // 2 meals
      expect(est[BudgetCategory.entrance], 200);
      expect(est[BudgetCategory.activities], 0);
      expect(est[BudgetCategory.pasalubong], 150);
      expect(est[BudgetCategory.other], 150); // 10% of 1,400
      expect(est.values.every((v) => v >= 0), isTrue);
    });

    for (final target in [1000, 2500, 777, 50, 1, 0]) {
      test('auto-split sums exactly to ₱$target', () {
        final est = TrailBudgetEstimator.estimate(
          totalKm: 45,
          totalMinutes: 300,
          stopCategories: const ['eat_drink', 'nature_outdoors'],
          targetTotalPhp: target,
        );
        expect(TrailBudgetEstimator.total(est), target);
        expect(est.values.every((v) => v >= 0), isTrue);
      });
    }

    test('barkada of 4 scales per-person costs, shares one vehicle', () {
      final one = TrailBudgetEstimator.estimate(
        totalKm: 20,
        totalMinutes: 120,
        stopCategories: const ['eat_drink'],
      );
      final four = TrailBudgetEstimator.estimate(
        totalKm: 20,
        totalMinutes: 120,
        stopCategories: const ['eat_drink'],
        travelersCount: 4,
      );
      expect(four[BudgetCategory.food], one[BudgetCategory.food]! * 4);
      expect(four[BudgetCategory.transport], one[BudgetCategory.transport]);
      final plan = TrailBudgetPlan(
        trailId: 't',
        trailTitle: 'T',
        totalBudgetPhp: 1000,
        travelersCount: 3,
        updatedAt: DateTime.utc(2026),
      );
      expect(plan.perPersonBudgetPhp, 334);
    });

    test('zero-stop zero-km trail falls back without errors', () {
      final est = TrailBudgetEstimator.estimate(totalKm: 0, totalMinutes: 0);
      expect(est.values.every((v) => v >= 0), isTrue);
      expect(est[BudgetCategory.transport], 150);
      expect(est[BudgetCategory.food], 250);
      final split = TrailBudgetEstimator.split(900, const {});
      expect(TrailBudgetEstimator.total(split), 900);
    });
  });

  group('TrailBudgetVault', () {
    late Directory dir;
    late TrailBudgetVault vault;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('jdq_budget_test_');
      vault = TrailBudgetVault(baseDirProvider: () async => dir);
    });

    tearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    test('save → load round-trip keeps everything', () async {
      final plan = TrailBudgetPlan(
        trailId: 'trail/1',
        trailTitle: 'Coastal run',
        totalBudgetPhp: 2500,
        travelersCount: 4,
        allocations: const {
          BudgetCategory.transport: 600,
          BudgetCategory.food: 1200,
        },
        expenses: [
          TrailExpense(
            id: 'e1',
            category: BudgetCategory.entrance,
            amountPhp: 150,
            note: 'Falls',
            stopPosition: 1,
            stopName: 'Bolinao Falls',
            createdAt: DateTime.utc(2026, 12, 8),
          ),
        ],
        updatedAt: DateTime.utc(2026, 12, 8),
      );
      await vault.saveBudget(plan);
      final loaded = await vault.loadBudget('trail/1');
      expect(loaded, isNotNull);
      expect(loaded!.totalBudgetPhp, 2500);
      expect(loaded.travelersCount, 4);
      expect(loaded.plannedForCategory(BudgetCategory.food), 1200);
      expect(loaded.expenses.single.stopName, 'Bolinao Falls');
      expect(loaded.spentForStop(1), 150);
      expect((await vault.loadAllBudgets()).keys, ['trail/1']);
    });

    test('add and delete expense update totals and over-budget', () async {
      await vault.saveBudget(TrailBudgetPlan(
        trailId: 'x',
        trailTitle: 'X',
        totalBudgetPhp: 500,
        updatedAt: DateTime.utc(2026),
      ));
      var plan = await vault.addExpense(
        'x',
        TrailExpense(
          id: 'a',
          category: BudgetCategory.food,
          amountPhp: 450,
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(plan.totalSpentPhp, 450);
      expect(plan.remainingPhp, 50);
      expect(plan.isNearLimit, isTrue);
      plan = await vault.addExpense(
        'x',
        TrailExpense(
          id: 'b',
          category: BudgetCategory.transport,
          amountPhp: 100,
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(plan.isOverBudget, isTrue);
      expect(plan.remainingPhp, -50);
      plan = await vault.deleteExpense('x', 'b');
      expect(plan.isOverBudget, isFalse);
      expect(plan.totalSpentPhp, 450);
    });

    test('corrupt JSON loads as null', () async {
      final trailDir = Directory(
          '${dir.path}${Platform.pathSeparator}trail_budgets${Platform.pathSeparator}bad');
      await trailDir.create(recursive: true);
      await File('${trailDir.path}${Platform.pathSeparator}budget.json')
          .writeAsString('{not json');
      expect(await vault.loadBudget('bad'), isNull);
      expect(await vault.loadAllBudgets(), isEmpty);
    });

    test('ensureBudget seeds an estimate once', () async {
      final first = await vault.ensureBudget(
        trailId: 'seed',
        trailTitle: 'Seed',
        totalKm: 45,
        totalMinutes: 300,
        stopCategories: const ['eat_drink'],
      );
      expect(first.totalBudgetPhp, first.allocatedPhp);
      expect(first.totalBudgetPhp, greaterThan(0));
      await vault.saveBudget(first.copyWith(totalBudgetPhp: 999));
      final again = await vault.ensureBudget(
        trailId: 'seed',
        trailTitle: 'Seed',
        totalKm: 45,
        totalMinutes: 300,
      );
      expect(again.totalBudgetPhp, 999);
    });
  });

  group('TrailBudgetSheet', () {
    late _MemoryVault vault;

    Future<void> pumpSheet(
      WidgetTester tester, {
      Size size = const Size(400, 900),
      double textScale = 1.0,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [trailBudgetVaultProvider.overrideWithValue(vault)],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: TrailBudgetSheet(
                trailId: 'trail-1',
                trailTitle: 'Coastal run',
                totalKm: 45,
                totalMinutes: 300,
                stops: _stops,
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    Text textOf(WidgetTester tester, String key) =>
        tester.widget<Text>(find.byKey(ValueKey(key)));

    setUp(() => vault = _MemoryVault());

    testWidgets('preset + AUTO-SPLIT updates total and categories',
        (tester) async {
      await pumpSheet(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('budget_preset_2000')));
      await tester.tap(find.byKey(const ValueKey('budget_preset_2000')));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'budget_total_value').data, '₱2,000');
      await tester.ensureVisible(find.byKey(const ValueKey('budget_auto_split')));
      await tester.tap(find.byKey(const ValueKey('budget_auto_split')));
      await tester.pumpAndSettle();
      final plan = vault.store['trail-1']!;
      expect(plan.totalBudgetPhp, 2000);
      expect(plan.allocatedPhp, 2000);
      expect(find.text('Fully allocated'), findsOneWidget);
    });

    testWidgets('barkada + recalculates per-person', (tester) async {
      await pumpSheet(tester);
      await tester.tap(find.byKey(const ValueKey('budget_preset_2000')));
      await tester.pumpAndSettle();
      expect(find.text('₱2,000 / person'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('budget_group_plus')));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'budget_group_count').data, '2');
      expect(find.text('₱1,000 / person'), findsOneWidget);
    });

    testWidgets('over-budget expense shows OVER and appears by stop; delete restores',
        (tester) async {
      await pumpSheet(tester);
      await tester.tap(find.byKey(const ValueKey('budget_preset_500')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('budget_tab_expenses')));
      await tester.pumpAndSettle();
      expect(find.text('No expenses logged yet'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('budget_log_expense')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('budget_expense_amount')), '650');
      await tester.tap(find.byKey(const ValueKey('budget_expense_stop_1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('budget_expense_save')));
      await tester.tap(find.byKey(const ValueKey('budget_expense_save')));
      await tester.pumpAndSettle();

      expect(find.text('OVER'), findsOneWidget);
      expect(textOf(tester, 'budget_left_value').data, '-₱150');
      final id = vault.store['trail-1']!.expenses.single.id;
      expect(find.byKey(ValueKey('budget_expense_$id')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('budget_tab_by_stop')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('budget_stop_1')),
          matching: find.text('₱650'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('budget_tab_expenses')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('budget_expense_delete_$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('budget_expense_delete_confirm')));
      await tester.pumpAndSettle();
      expect(find.text('LEFT'), findsOneWidget);
      expect(textOf(tester, 'budget_left_value').data, '₱500');
      expect(vault.store['trail-1']!.expenses, isEmpty);
    });

    testWidgets('rejects a zero amount', (tester) async {
      await pumpSheet(tester);
      await tester.tap(find.byKey(const ValueKey('budget_tab_expenses')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('budget_log_expense')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('budget_expense_save')));
      await tester.tap(find.byKey(const ValueKey('budget_expense_save')));
      await tester.pumpAndSettle();
      expect(find.text('Enter an amount above ₱0.'), findsOneWidget);
      expect(vault.store['trail-1']!.expenses, isEmpty);
    });
  });
}
