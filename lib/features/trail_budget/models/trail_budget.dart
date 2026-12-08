import 'dart:convert';

/// Plan 132: a trail trip budget, stored on the device only.

enum BudgetCategory {
  transport('transport', 'Transport'),
  food('food', 'Food & Drinks'),
  entrance('entrance', 'Entrance & Fees'),
  activities('activities', 'Activities'),
  pasalubong('pasalubong', 'Pasalubong'),
  other('other', 'Other');

  final String key;
  final String label;
  const BudgetCategory(this.key, this.label);

  static BudgetCategory fromKey(String? key) => BudgetCategory.values.firstWhere(
        (c) => c.key == key,
        orElse: () => BudgetCategory.other,
      );
}

/// Whole pesos with thousands separators: 1250 → ₱1,250, -200 → -₱200.
String formatPhp(int amount) {
  final negative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return '${negative ? '-' : ''}₱$buffer';
}

int _clampInt(Object? value, int min, int max, int fallback) {
  final parsed = value is num ? value.toInt() : int.tryParse('$value');
  if (parsed == null) return fallback;
  return parsed.clamp(min, max);
}

const int kMaxExpensePhp = 999999;
const int kMaxBudgetPhp = 9999999;
const int kMaxTravelers = 20;
const int kMaxExpenseNote = 80;

class TrailExpense {
  final String id;
  final BudgetCategory category;
  final int amountPhp;
  final String note;
  final int? stopPosition;
  final String? stopName;
  final DateTime createdAt;

  TrailExpense({
    required this.id,
    required this.category,
    required int amountPhp,
    String note = '',
    this.stopPosition,
    this.stopName,
    required this.createdAt,
  })  : amountPhp = amountPhp.clamp(1, kMaxExpensePhp),
        note = _trimNote(note);

  static String _trimNote(String note) {
    final trimmed = note.trim();
    return trimmed.length > kMaxExpenseNote
        ? trimmed.substring(0, kMaxExpenseNote)
        : trimmed;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.key,
        'amount_php': amountPhp,
        'note': note,
        if (stopPosition != null) 'stop_position': stopPosition,
        if (stopName != null) 'stop_name': stopName,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory TrailExpense.fromJson(Map<String, dynamic> json) => TrailExpense(
        id: '${json['id'] ?? ''}',
        category: BudgetCategory.fromKey(json['category'] as String?),
        amountPhp: _clampInt(json['amount_php'], 1, kMaxExpensePhp, 1),
        note: '${json['note'] ?? ''}',
        stopPosition: json['stop_position'] is num
            ? (json['stop_position'] as num).toInt()
            : null,
        stopName: json['stop_name'] as String?,
        createdAt: DateTime.tryParse('${json['created_at']}') ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
}

class TrailBudgetPlan {
  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final String trailId;
  final String trailTitle;
  final int totalBudgetPhp;
  final int travelersCount;
  final Map<BudgetCategory, int> allocations;
  final List<TrailExpense> expenses;
  final DateTime updatedAt;

  TrailBudgetPlan({
    this.schemaVersion = currentSchemaVersion,
    required this.trailId,
    required this.trailTitle,
    required int totalBudgetPhp,
    int travelersCount = 1,
    Map<BudgetCategory, int> allocations = const {},
    List<TrailExpense> expenses = const [],
    required this.updatedAt,
  })  : totalBudgetPhp = totalBudgetPhp.clamp(0, kMaxBudgetPhp),
        travelersCount = travelersCount.clamp(1, kMaxTravelers),
        allocations = Map.unmodifiable({
          for (final c in BudgetCategory.values)
            c: (allocations[c] ?? 0) < 0 ? 0 : (allocations[c] ?? 0),
        }),
        expenses = List.unmodifiable(expenses);

  int get allocatedPhp => allocations.values.fold<int>(0, (a, b) => a + b);
  int get unallocatedPhp => totalBudgetPhp - allocatedPhp;
  int get totalSpentPhp => expenses.fold<int>(0, (a, e) => a + e.amountPhp);
  int get remainingPhp => totalBudgetPhp - totalSpentPhp;
  double get spentRatio =>
      totalBudgetPhp <= 0 ? 0.0 : totalSpentPhp / totalBudgetPhp;
  bool get isOverBudget => totalBudgetPhp > 0 && totalSpentPhp > totalBudgetPhp;
  bool get isNearLimit =>
      totalBudgetPhp > 0 && spentRatio >= 0.85 && !isOverBudget;
  int get perPersonBudgetPhp => (totalBudgetPhp / travelersCount).ceil();
  int get perPersonSpentPhp => (totalSpentPhp / travelersCount).ceil();

  int spentForCategory(BudgetCategory cat) => expenses
      .where((e) => e.category == cat)
      .fold<int>(0, (a, e) => a + e.amountPhp);

  int plannedForCategory(BudgetCategory cat) => allocations[cat] ?? 0;

  int spentForStop(int stopPosition) => expenses
      .where((e) => e.stopPosition == stopPosition)
      .fold<int>(0, (a, e) => a + e.amountPhp);

  TrailBudgetPlan copyWith({
    String? trailTitle,
    int? totalBudgetPhp,
    int? travelersCount,
    Map<BudgetCategory, int>? allocations,
    List<TrailExpense>? expenses,
    DateTime? updatedAt,
  }) =>
      TrailBudgetPlan(
        schemaVersion: schemaVersion,
        trailId: trailId,
        trailTitle: trailTitle ?? this.trailTitle,
        totalBudgetPhp: totalBudgetPhp ?? this.totalBudgetPhp,
        travelersCount: travelersCount ?? this.travelersCount,
        allocations: allocations ?? this.allocations,
        expenses: expenses ?? this.expenses,
        updatedAt: updatedAt ?? DateTime.now().toUtc(),
      );

  Map<String, dynamic> toJson() => {
        'schema_version': schemaVersion,
        'trail_id': trailId,
        'trail_title': trailTitle,
        'total_budget_php': totalBudgetPhp,
        'travelers_count': travelersCount,
        'allocations': {
          for (final entry in allocations.entries) entry.key.key: entry.value,
        },
        'expenses': [for (final e in expenses) e.toJson()],
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  String toEncodedJson() => jsonEncode(toJson());

  factory TrailBudgetPlan.fromJson(Map<String, dynamic> json) {
    final rawAlloc = json['allocations'];
    final allocations = <BudgetCategory, int>{};
    if (rawAlloc is Map) {
      for (final entry in rawAlloc.entries) {
        final cat = BudgetCategory.values
            .where((c) => c.key == entry.key)
            .firstOrNull;
        if (cat == null) continue;
        allocations[cat] = _clampInt(entry.value, 0, kMaxBudgetPhp, 0);
      }
    }
    final rawExpenses = json['expenses'];
    final expenses = <TrailExpense>[
      if (rawExpenses is List)
        for (final e in rawExpenses)
          if (e is Map) TrailExpense.fromJson(Map<String, dynamic>.from(e)),
    ];
    return TrailBudgetPlan(
      schemaVersion: _clampInt(json['schema_version'], 1, 1 << 30, 1),
      trailId: '${json['trail_id'] ?? ''}',
      trailTitle: '${json['trail_title'] ?? ''}',
      totalBudgetPhp: _clampInt(json['total_budget_php'], 0, kMaxBudgetPhp, 0),
      travelersCount: _clampInt(json['travelers_count'], 1, kMaxTravelers, 1),
      allocations: allocations,
      expenses: expenses,
      updatedAt: DateTime.tryParse('${json['updated_at']}') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}
