import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../models/trail_budget.dart';
import 'trail_budget_estimator.dart';

/// Incremented whenever a trail budget changes, so screens watching it reload.
final trailBudgetRevisionProvider = StateProvider<int>((ref) => 0);

/// Plan 132: device-local, crash-safe storage for trail budgets
/// (`<appSupport>/trail_budgets/<trailId>/budget.json`). Mirrors
/// TrailVlogVault.
class TrailBudgetVault {
  final Future<Directory> Function() _baseDirProvider;

  TrailBudgetVault({Future<Directory> Function()? baseDirProvider})
      : _baseDirProvider = baseDirProvider ?? getApplicationSupportDirectory;

  String _safeId(String trailId) {
    final cleaned = trailId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return cleaned.isEmpty ? 'trail' : cleaned;
  }

  Future<Directory> _rootDir() async {
    final base = await _baseDirProvider();
    final root =
        Directory('${base.path}${Platform.pathSeparator}trail_budgets');
    if (!await root.exists()) {
      await root.create(recursive: true);
    }
    return root;
  }

  Future<Directory> _trailDir(String trailId) async {
    final root = await _rootDir();
    final dir =
        Directory('${root.path}${Platform.pathSeparator}${_safeId(trailId)}');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  File _budgetFile(Directory dir) =>
      File('${dir.path}${Platform.pathSeparator}budget.json');

  TrailBudgetPlan? _decode(String text) {
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) return null;
      final plan = TrailBudgetPlan.fromJson(Map<String, dynamic>.from(decoded));
      return plan.trailId.isEmpty ? null : plan;
    } catch (_) {
      return null;
    }
  }

  Future<TrailBudgetPlan?> loadBudget(String trailId) async {
    final root = await _rootDir();
    final dir =
        Directory('${root.path}${Platform.pathSeparator}${_safeId(trailId)}');
    if (!await dir.exists()) return null;
    final file = _budgetFile(dir);
    if (!await file.exists()) return null;
    try {
      return _decode(await file.readAsString());
    } on FileSystemException {
      return null;
    }
  }

  Future<void> saveBudget(TrailBudgetPlan plan) async {
    final dir = await _trailDir(plan.trailId);
    final target = _budgetFile(dir);
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsString(plan.toEncodedJson(), flush: true);
    if (await target.exists()) {
      await target.delete();
    }
    await tmp.rename(target.path);
  }

  /// The saved plan, or a new one seeded with the trail's estimate.
  Future<TrailBudgetPlan> ensureBudget({
    required String trailId,
    required String trailTitle,
    required double totalKm,
    required int totalMinutes,
    List<String> stopCategories = const [],
  }) async {
    final existing = await loadBudget(trailId);
    if (existing != null) return existing;
    final allocations = TrailBudgetEstimator.estimate(
      totalKm: totalKm,
      totalMinutes: totalMinutes,
      stopCategories: stopCategories,
    );
    final created = TrailBudgetPlan(
      trailId: trailId,
      trailTitle: trailTitle,
      totalBudgetPhp: TrailBudgetEstimator.total(allocations),
      allocations: allocations,
      updatedAt: DateTime.now().toUtc(),
    );
    await saveBudget(created);
    return created;
  }

  Future<TrailBudgetPlan> addExpense(
    String trailId,
    TrailExpense expense,
  ) async {
    final existing = await loadBudget(trailId) ??
        TrailBudgetPlan(
          trailId: trailId,
          trailTitle: '',
          totalBudgetPhp: 0,
          updatedAt: DateTime.now().toUtc(),
        );
    final updated = existing.copyWith(
      expenses: [...existing.expenses, expense],
    );
    await saveBudget(updated);
    return updated;
  }

  Future<TrailBudgetPlan> deleteExpense(
    String trailId,
    String expenseId,
  ) async {
    final existing = await loadBudget(trailId);
    if (existing == null) {
      throw StateError('No budget for trail $trailId');
    }
    final updated = existing.copyWith(
      expenses: existing.expenses.where((e) => e.id != expenseId).toList(),
    );
    await saveBudget(updated);
    return updated;
  }

  Future<void> deleteBudget(String trailId) async {
    final root = await _rootDir();
    final dir =
        Directory('${root.path}${Platform.pathSeparator}${_safeId(trailId)}');
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  /// Every saved plan by trail id (for the trail catalog's budget chips).
  Future<Map<String, TrailBudgetPlan>> loadAllBudgets() async {
    final root = await _rootDir();
    final plans = <String, TrailBudgetPlan>{};
    final entities = await root.list(followLinks: false).toList();
    for (final entity in entities) {
      if (entity is! Directory) continue;
      final file = _budgetFile(entity);
      try {
        if (!await file.exists()) continue;
        final plan = _decode(await file.readAsString());
        if (plan != null) plans[plan.trailId] = plan;
      } on FileSystemException {
        // Skip unreadable entries.
      }
    }
    return plans;
  }
}

final trailBudgetVaultProvider =
    Provider<TrailBudgetVault>((ref) => TrailBudgetVault());

final trailBudgetProvider =
    FutureProvider.family<TrailBudgetPlan?, String>((ref, trailId) async {
  ref.watch(trailBudgetRevisionProvider);
  return ref.read(trailBudgetVaultProvider).loadBudget(trailId);
});

final allTrailBudgetsProvider =
    FutureProvider<Map<String, TrailBudgetPlan>>((ref) async {
  ref.watch(trailBudgetRevisionProvider);
  return ref.read(trailBudgetVaultProvider).loadAllBudgets();
});
