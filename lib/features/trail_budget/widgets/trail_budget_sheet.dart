import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_input.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/pixel/pixel_text_3d.dart';
import '../../navigation/widgets/nav_pixel_art.dart';
import '../../quests/widgets/fit_pixel_segmented.dart';
import '../../trail/models/trail_models.dart';
import '../models/trail_budget.dart';
import '../services/trail_budget_estimator.dart';
import '../services/trail_budget_vault.dart';
import 'trail_budget_art.dart';

enum TrailBudgetTab { allocate, expenses, byStop }

const _presets = [500, 1000, 2000, 3500, 5000];

int? _parsePhp(String text) {
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  return int.tryParse(digits);
}

/// Plan 132: the trip purse. Budget, barkada split, category allocation,
/// expense log and per-stop ledger for one trail, stored on the device.
class TrailBudgetSheet extends ConsumerStatefulWidget {
  const TrailBudgetSheet({
    super.key,
    required this.trailId,
    required this.trailTitle,
    required this.totalKm,
    required this.totalMinutes,
    this.stops = const [],
    this.stopCategories = const [],
    this.initialStopPosition,
    this.initialTab = TrailBudgetTab.allocate,
    this.openLogForm = false,
  });

  final String trailId;
  final String trailTitle;
  final double totalKm;
  final int totalMinutes;
  final List<TrailStop> stops;

  /// Categories used for the estimate when [stops] is empty (locked trail).
  final List<String> stopCategories;
  final int? initialStopPosition;
  final TrailBudgetTab initialTab;

  /// Opens the log-expense form as soon as the purse loads (arrival shortcut).
  final bool openLogForm;

  static Future<void> show(
    BuildContext context, {
    required String trailId,
    required String trailTitle,
    required double totalKm,
    required int totalMinutes,
    List<TrailStop> stops = const [],
    List<String> stopCategories = const [],
    int? initialStopPosition,
    TrailBudgetTab initialTab = TrailBudgetTab.allocate,
    bool openLogForm = false,
  }) {
    return showPixelSheet<void>(
      context: context,
      title: trailTitle,
      subtitle: 'Trip purse',
      size: PixelSheetSize.tall,
      builder: (_) => TrailBudgetSheet(
        trailId: trailId,
        trailTitle: trailTitle,
        totalKm: totalKm,
        totalMinutes: totalMinutes,
        stops: stops,
        stopCategories: stopCategories,
        initialStopPosition: initialStopPosition,
        initialTab: initialTab,
        openLogForm: openLogForm,
      ),
    );
  }

  @override
  ConsumerState<TrailBudgetSheet> createState() => _TrailBudgetSheetState();
}

class _TrailBudgetSheetState extends ConsumerState<TrailBudgetSheet> {
  TrailBudgetPlan? _plan;
  Object? _error;
  late TrailBudgetTab _tab = widget.initialTab;
  final _totalController = TextEditingController();

  List<String> get _categories => widget.stops.isNotEmpty
      ? [for (final s in widget.stops) s.category]
      : widget.stopCategories;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _totalController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final plan = await ref.read(trailBudgetVaultProvider).ensureBudget(
            trailId: widget.trailId,
            trailTitle: widget.trailTitle,
            totalKm: widget.totalKm,
            totalMinutes: widget.totalMinutes,
            stopCategories: _categories,
          );
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _totalController.text = plan.totalBudgetPhp.toString();
      });
      if (widget.openLogForm) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _logExpense(stopPosition: widget.initialStopPosition);
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _save(TrailBudgetPlan next) async {
    setState(() => _plan = next);
    await ref.read(trailBudgetVaultProvider).saveBudget(next);
    if (!mounted) return;
    ref.read(trailBudgetRevisionProvider.notifier).state++;
  }

  void _setTotal(int total, {bool syncField = true}) {
    final plan = _plan;
    if (plan == null) return;
    if (syncField) _totalController.text = total.toString();
    _save(plan.copyWith(totalBudgetPhp: total));
  }

  void _autoSplit() {
    final plan = _plan;
    if (plan == null) return;
    if (plan.totalBudgetPhp <= 0) {
      final estimate = TrailBudgetEstimator.estimate(
        totalKm: widget.totalKm,
        totalMinutes: widget.totalMinutes,
        stopCategories: _categories,
        travelersCount: plan.travelersCount,
      );
      final total = TrailBudgetEstimator.total(estimate);
      _totalController.text = total.toString();
      _save(plan.copyWith(totalBudgetPhp: total, allocations: estimate));
      return;
    }
    _save(plan.copyWith(
      allocations: TrailBudgetEstimator.estimate(
        totalKm: widget.totalKm,
        totalMinutes: widget.totalMinutes,
        stopCategories: _categories,
        travelersCount: plan.travelersCount,
        targetTotalPhp: plan.totalBudgetPhp,
      ),
    ));
  }

  void _setTravelers(int count) {
    final plan = _plan;
    if (plan == null) return;
    _save(plan.copyWith(travelersCount: count.clamp(1, kMaxTravelers)));
  }

  void _setAllocation(BudgetCategory cat, int value) {
    final plan = _plan;
    if (plan == null) return;
    final next = Map<BudgetCategory, int>.of(plan.allocations);
    next[cat] = value.clamp(0, kMaxBudgetPhp);
    _save(plan.copyWith(allocations: next));
  }

  Future<void> _editAllocation(BudgetCategory cat) async {
    final plan = _plan;
    if (plan == null) return;
    final controller =
        TextEditingController(text: plan.plannedForCategory(cat).toString());
    final value = await showPixelDialog<int>(
      context: context,
      title: cat.label,
      actions: const [],
      showClose: true,
      content: Builder(
        builder: (dialogContext) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PixelTextField(
              key: const ValueKey('budget_alloc_field'),
              controller: controller,
              label: 'Planned (₱)',
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            const SizedBox(height: 12),
            PixelButton(
              key: const ValueKey('budget_alloc_save'),
              label: 'SAVE',
              expand: true,
              onPressed: () => Navigator.of(dialogContext)
                  .pop(_parsePhp(controller.text) ?? 0),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (value != null) _setAllocation(cat, value);
  }

  Future<void> _logExpense({int? stopPosition}) async {
    final plan = _plan;
    if (plan == null) return;
    final expense = await showPixelDialog<TrailExpense>(
      context: context,
      title: 'Log expense',
      actions: const [],
      showClose: true,
      content: _LogExpenseForm(
        stops: widget.stops,
        initialStopPosition: stopPosition,
      ),
    );
    if (expense == null || !mounted) return;
    final current = _plan ?? plan;
    await _save(current.copyWith(expenses: [...current.expenses, expense]));
    if (mounted) showPixelToast(context, 'Logged ${formatPhp(expense.amountPhp)}');
  }

  Future<void> _deleteExpense(TrailExpense expense) async {
    final confirmed = await showPixelDialog<bool>(
      context: context,
      title: 'Delete expense?',
      message:
          '${formatPhp(expense.amountPhp)} · ${expense.note.isNotEmpty ? expense.note : expense.category.label}',
      actions: [
        Builder(
          builder: (c) => PixelButton(
            label: 'KEEP',
            variant: PixelButtonVariant.secondary,
            compact: true,
            onPressed: () => Navigator.of(c).pop(false),
          ),
        ),
        Builder(
          builder: (c) => PixelButton(
            key: const ValueKey('budget_expense_delete_confirm'),
            label: 'DELETE',
            variant: PixelButtonVariant.danger,
            compact: true,
            onPressed: () => Navigator.of(c).pop(true),
          ),
        ),
      ],
    );
    final plan = _plan;
    if (confirmed != true || plan == null || !mounted) return;
    await _save(plan.copyWith(
      expenses: plan.expenses.where((e) => e.id != expense.id).toList(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    if (_error != null) {
      return const PixelEmptyState(
        icon: TrailBudgetArt.purse,
        title: 'Purse unavailable',
        message: 'This budget could not be opened on this phone.',
      );
    }
    if (plan == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: PixelLoader(label: 'Opening purse')),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PurseHeader(
          plan: plan,
          onMinus: plan.travelersCount > 1
              ? () => _setTravelers(plan.travelersCount - 1)
              : null,
          onPlus: plan.travelersCount < kMaxTravelers
              ? () => _setTravelers(plan.travelersCount + 1)
              : null,
          onBudgetTap: () => setState(() => _tab = TrailBudgetTab.allocate),
        ),
        const SizedBox(height: 12),
        FitPixelSegmented(
          items: const ['ALLOCATE', 'EXPENSES', 'BY STOP'],
          itemKeys: const [
            ValueKey('budget_tab_allocate'),
            ValueKey('budget_tab_expenses'),
            ValueKey('budget_tab_by_stop'),
          ],
          selectedIndex: _tab.index,
          onChanged: (i) => setState(() => _tab = TrailBudgetTab.values[i]),
        ),
        const SizedBox(height: 12),
        switch (_tab) {
          TrailBudgetTab.allocate => _buildAllocate(context, plan),
          TrailBudgetTab.expenses => _buildExpenses(context, plan),
          TrailBudgetTab.byStop => _buildByStop(context, plan),
        },
      ],
    );
  }

  Widget _buildAllocate(BuildContext context, TrailBudgetPlan plan) {
    final grid = PixelGrid.of(context);
    final unallocated = plan.unallocatedPhp;
    final balance = unallocated == 0
        ? 'Fully allocated'
        : unallocated > 0
            ? '${formatPhp(unallocated)} unallocated'
            : 'Over-allocated by ${formatPhp(-unallocated)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PixelPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('TOTAL BUDGET', style: PixelType.labelSmall(context)),
              SizedBox(height: grid.px(1)),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in _presets)
                    PixelButton(
                      key: ValueKey('budget_preset_$p'),
                      label: formatPhp(p),
                      compact: true,
                      variant: plan.totalBudgetPhp == p
                          ? PixelButtonVariant.primary
                          : PixelButtonVariant.secondary,
                      onPressed: () => _setTotal(p),
                    ),
                ],
              ),
              SizedBox(height: grid.px(2)),
              PixelTextField(
                key: const ValueKey('budget_total_field'),
                controller: _totalController,
                label: 'Custom total (₱)',
                keyboardType: TextInputType.number,
                onChanged: (text) =>
                    _setTotal(_parsePhp(text) ?? 0, syncField: false),
              ),
              SizedBox(height: grid.px(2)),
              PixelButton(
                key: const ValueKey('budget_auto_split'),
                label: 'AUTO-SPLIT',
                compact: true,
                expand: true,
                onPressed: _autoSplit,
              ),
              SizedBox(height: grid.px(1)),
              Text(
                'Auto-split uses typical day-trip rates, not real prices.',
                style: PixelType.small(context, color: PixelPalette.slate),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PixelPanel(
          key: const ValueKey('budget_balance_strip'),
          style: PixelBoxStyle.slot,
          sunken: true,
          padding: 2,
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Allocated ${formatPhp(plan.allocatedPhp)} / ${formatPhp(plan.totalBudgetPhp)}',
                style: PixelType.body(context),
              ),
              Text(
                balance,
                style: PixelType.small(
                  context,
                  color: unallocated < 0
                      ? PixelPalette.red
                      : unallocated == 0
                          ? PixelPalette.greenDark
                          : PixelPalette.slate,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PixelPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final cat in BudgetCategory.values) ...[
                if (cat != BudgetCategory.values.first)
                  const Divider(height: 16),
                _CategoryRow(
                  plan: plan,
                  category: cat,
                  onMinus: () =>
                      _setAllocation(cat, plan.plannedForCategory(cat) - 50),
                  onPlus: () =>
                      _setAllocation(cat, plan.plannedForCategory(cat) + 50),
                  onEdit: () => _editAllocation(cat),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExpenses(BuildContext context, TrailBudgetPlan plan) {
    final rows = plan.expenses.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PixelButton(
          key: const ValueKey('budget_log_expense'),
          label: '+ LOG EXPENSE',
          expand: true,
          onPressed: () =>
              _logExpense(stopPosition: widget.initialStopPosition),
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          const PixelEmptyState(
            icon: TrailBudgetArt.purse,
            title: 'No expenses logged yet',
            message: 'Log fares, food and entrance fees as you go.',
          )
        else
          PixelPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final e in rows) ...[
                  if (e != rows.first) const Divider(height: 12),
                  _ExpenseRow(expense: e, onDelete: () => _deleteExpense(e)),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildByStop(BuildContext context, TrailBudgetPlan plan) {
    final general =
        plan.expenses.where((e) => e.stopPosition == null).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.stops.isEmpty)
          PixelPanel(
            style: PixelBoxStyle.slot,
            sunken: true,
            padding: 2,
            child: Text(
              'Stops show here once the trail is unlocked and loaded. Log trip-wide costs below.',
              style: PixelType.body(context, color: PixelPalette.slate),
            ),
          )
        else
          for (final stop in widget.stops) ...[
            _StopBucket(
              key: ValueKey('budget_stop_${stop.position}'),
              title: '#${stop.position} ${stop.name}',
              category: stop.category,
              total: plan.spentForStop(stop.position),
              expenses: plan.expenses
                  .where((e) => e.stopPosition == stop.position)
                  .toList(),
              addKey: ValueKey('budget_stop_add_${stop.position}'),
              onAdd: () => _logExpense(stopPosition: stop.position),
            ),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 4),
        _StopBucket(
          key: const ValueKey('budget_stop_general'),
          title: 'General / Trip-wide',
          total: general.fold<int>(0, (a, e) => a + e.amountPhp),
          expenses: general,
          addKey: const ValueKey('budget_stop_add_general'),
          onAdd: () => _logExpense(),
        ),
      ],
    );
  }
}

class _PurseHeader extends StatelessWidget {
  const _PurseHeader({
    required this.plan,
    required this.onMinus,
    required this.onPlus,
    required this.onBudgetTap,
  });

  final TrailBudgetPlan plan;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final VoidCallback onBudgetTap;

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    final over = plan.isOverBudget;
    final barColor = over
        ? PixelPalette.red
        : plan.isNearLimit
            ? PixelPalette.amber
            : PixelPalette.greenBright;
    Widget stat(String label, String value, Color color, {Key? key}) =>
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: PixelType.labelSmall(context, color: PixelPalette.sunLight),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  key: key,
                  style: PixelType.title(context, color: color),
                ),
              ),
            ],
          ),
        );
    return PixelPanel(
      key: const ValueKey('budget_header'),
      style: PixelBoxStyle.darkWood,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Semantics(
                  button: true,
                  label: 'Edit budget',
                  child: GestureDetector(
                    onTap: onBudgetTap,
                    behavior: HitTestBehavior.opaque,
                    child: Row(
                      children: [
                        stat('BUDGET', formatPhp(plan.totalBudgetPhp),
                            PixelPalette.paper,
                            key: const ValueKey('budget_total_value')),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: grid.px(2)),
              stat('SPENT', formatPhp(plan.totalSpentPhp), PixelPalette.paper,
                  key: const ValueKey('budget_spent_value')),
              SizedBox(width: grid.px(2)),
              stat(
                over ? 'OVER' : 'LEFT',
                formatPhp(plan.remainingPhp),
                over ? PixelPalette.redLight : PixelPalette.greenLight,
                key: const ValueKey('budget_left_value'),
              ),
            ],
          ),
          SizedBox(height: grid.px(2)),
          PixelProgressBar(
            value: plan.spentRatio.clamp(0.0, 1.0),
            color: barColor,
            idle: false,
          ),
          SizedBox(height: grid.px(2)),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'GROUP',
                style: PixelType.labelSmall(context, color: PixelPalette.sunLight),
              ),
              PixelButton(
                key: const ValueKey('budget_group_minus'),
                label: '-',
                compact: true,
                variant: PixelButtonVariant.secondary,
                onPressed: onMinus,
              ),
              Text(
                '${plan.travelersCount}',
                key: const ValueKey('budget_group_count'),
                style: PixelType.title(context, color: PixelPalette.paper),
              ),
              PixelButton(
                key: const ValueKey('budget_group_plus'),
                label: '+',
                compact: true,
                variant: PixelButtonVariant.secondary,
                onPressed: onPlus,
              ),
              PixelChip(
                '${formatPhp(plan.perPersonBudgetPhp)} / person',
                key: const ValueKey('budget_per_person'),
              ),
              if (plan.totalSpentPhp > 0)
                PixelChip(
                  'Spent ${formatPhp(plan.perPersonSpentPhp)} / ea',
                  key: const ValueKey('budget_per_person_spent'),
                  style: PixelBoxStyle.parchment,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.plan,
    required this.category,
    required this.onMinus,
    required this.onPlus,
    required this.onEdit,
  });

  final TrailBudgetPlan plan;
  final BudgetCategory category;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final planned = plan.plannedForCategory(category);
    final spent = plan.spentForCategory(category);
    final over = spent > planned;
    return Column(
      key: ValueKey('budget_cat_${category.key}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 24,
              child: Center(
                child: PixelIconFit(
                  TrailBudgetArt.forCategory(category),
                  box: 20,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(category.label, style: PixelType.label(context)),
                  Text(
                    'Spent ${formatPhp(spent)} / ${formatPhp(planned)}',
                    style: PixelType.small(
                      context,
                      color: over ? PixelPalette.red : PixelPalette.slate,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 6,
          runSpacing: 6,
          children: [
            PixelButton(
              key: ValueKey('budget_cat_minus_${category.key}'),
              label: '-50',
              compact: true,
              variant: PixelButtonVariant.secondary,
              onPressed: planned > 0 ? onMinus : null,
            ),
            PixelButton(
              key: ValueKey('budget_cat_edit_${category.key}'),
              label: formatPhp(planned),
              compact: true,
              variant: PixelButtonVariant.ghost,
              onPressed: onEdit,
            ),
            PixelButton(
              key: ValueKey('budget_cat_plus_${category.key}'),
              label: '+50',
              compact: true,
              variant: PixelButtonVariant.secondary,
              onPressed: onPlus,
            ),
          ],
        ),
        const SizedBox(height: 4),
        PixelProgressBar(
          value: planned <= 0
              ? (spent > 0 ? 1.0 : 0.0)
              : (spent / planned).clamp(0.0, 1.0),
          color: over ? PixelPalette.red : PixelPalette.greenBright,
          height: 3,
          idle: false,
        ),
      ],
    );
  }
}

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({required this.expense, required this.onDelete});

  final TrailExpense expense;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: ValueKey('budget_expense_${expense.id}'),
      children: [
        SizedBox.square(
          dimension: 24,
          child: Center(
            child: PixelIconFit(
              TrailBudgetArt.forCategory(expense.category),
              box: 20,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                expense.note.isNotEmpty ? expense.note : expense.category.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PixelType.body(context),
              ),
              Text(
                [
                  expense.category.label,
                  if (expense.stopPosition != null)
                    '#${expense.stopPosition} ${expense.stopName ?? ''}'.trim(),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PixelType.small(context, color: PixelPalette.slate),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Text(formatPhp(expense.amountPhp), style: PixelType.label(context)),
        PixelIconButton(
          key: ValueKey('budget_expense_delete_${expense.id}'),
          icon: pixelCloseArt,
          semanticLabel: 'Delete expense',
          boxed: false,
          iconHeight: 14,
          onPressed: onDelete,
        ),
      ],
    );
  }
}

class _StopBucket extends StatelessWidget {
  const _StopBucket({
    super.key,
    required this.title,
    this.category,
    required this.total,
    required this.expenses,
    required this.addKey,
    required this.onAdd,
  });

  final String title;
  final String? category;
  final int total;
  final List<TrailExpense> expenses;
  final Key addKey;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return PixelPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PixelType.label(context),
                ),
              ),
              const SizedBox(width: 6),
              Text(formatPhp(total), style: PixelType.label(context)),
            ],
          ),
          for (final e in expenses)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${formatPhp(e.amountPhp)} · ${e.note.isNotEmpty ? e.note : e.category.label}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PixelType.small(context, color: PixelPalette.slate),
              ),
            ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: PixelButton(
              key: addKey,
              label: '+ ₱',
              compact: true,
              variant: PixelButtonVariant.secondary,
              onPressed: onAdd,
            ),
          ),
        ],
      ),
    );
  }
}

/// The quick-entry form; pops the dialog with a [TrailExpense].
class _LogExpenseForm extends StatefulWidget {
  const _LogExpenseForm({required this.stops, this.initialStopPosition});

  final List<TrailStop> stops;
  final int? initialStopPosition;

  @override
  State<_LogExpenseForm> createState() => _LogExpenseFormState();
}

class _LogExpenseFormState extends State<_LogExpenseForm> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  BudgetCategory _category = BudgetCategory.food;
  int? _stop;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialStopPosition;
    if (initial != null && widget.stops.any((s) => s.position == initial)) {
      _stop = initial;
      final stop = widget.stops.firstWhere((s) => s.position == initial);
      _category = switch (stop.category) {
        'eat_drink' => BudgetCategory.food,
        'nature_outdoors' || 'culture_heritage' => BudgetCategory.entrance,
        'activities_wellness' => BudgetCategory.activities,
        'shopping_local' => BudgetCategory.pasalubong,
        _ => BudgetCategory.food,
      };
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = _parsePhp(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount above ₱0.');
      return;
    }
    if (amount > kMaxExpensePhp) {
      setState(() => _error = 'Max ${formatPhp(kMaxExpensePhp)} per expense.');
      return;
    }
    if (_note.text.trim().length > kMaxExpenseNote) {
      setState(() => _error = 'Note is up to $kMaxExpenseNote characters.');
      return;
    }
    final stop = _stop == null
        ? null
        : widget.stops.where((s) => s.position == _stop).firstOrNull;
    final now = DateTime.now();
    Navigator.of(context).pop(TrailExpense(
      id: 'exp_${now.microsecondsSinceEpoch}',
      category: _category,
      amountPhp: amount,
      note: _note.text,
      stopPosition: stop?.position,
      stopName: stop?.name,
      createdAt: now.toUtc(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    Widget choice(String label, bool selected, VoidCallback onTap, Key key) =>
        PixelButton(
          key: key,
          label: label,
          compact: true,
          variant: selected
              ? PixelButtonVariant.primary
              : PixelButtonVariant.secondary,
          onPressed: onTap,
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PixelTextField(
          key: const ValueKey('budget_expense_amount'),
          controller: _amount,
          label: 'Amount (₱)',
          keyboardType: TextInputType.number,
          errorText: _error,
          autofocus: true,
        ),
        const SizedBox(height: 12),
        Text('CATEGORY', style: PixelType.labelSmall(context)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in BudgetCategory.values)
              choice(c.label, _category == c,
                  () => setState(() => _category = c),
                  ValueKey('budget_expense_cat_${c.key}')),
          ],
        ),
        if (widget.stops.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('STOP', style: PixelType.labelSmall(context)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              choice('Trip-wide', _stop == null,
                  () => setState(() => _stop = null),
                  const ValueKey('budget_expense_stop_none')),
              for (final s in widget.stops)
                choice('#${s.position} ${s.name}', _stop == s.position,
                    () => setState(() => _stop = s.position),
                    ValueKey('budget_expense_stop_${s.position}')),
            ],
          ),
        ],
        const SizedBox(height: 12),
        PixelTextField(
          key: const ValueKey('budget_expense_note'),
          controller: _note,
          label: 'Note (optional)',
          hint: 'Falls entrance',
          maxLength: kMaxExpenseNote,
        ),
        const SizedBox(height: 12),
        PixelButton(
          key: const ValueKey('budget_expense_save'),
          label: 'SAVE EXPENSE',
          expand: true,
          onPressed: _submit,
        ),
      ],
    );
  }
}

/// Compact `₱spent / ₱budget` text for chips and HUD pills.
String trailBudgetShortLabel(TrailBudgetPlan? plan) {
  if (plan == null || plan.totalBudgetPhp <= 0) return '₱ BUDGET';
  return '${formatPhp(plan.totalSpentPhp)}/${formatPhp(plan.totalBudgetPhp)}';
}

/// Shared so hooks can show the right tint without duplicating thresholds.
Color trailBudgetTint(TrailBudgetPlan? plan) {
  if (plan == null) return PixelPalette.paper;
  if (plan.isOverBudget) return PixelPalette.redLight;
  if (plan.isNearLimit) return PixelPalette.sunLight;
  return PixelPalette.paper;
}

/// `NavPixelArt` re-export kept local so hooks need one import.
const trailBudgetCoinArt = NavPixelArt.coin;
