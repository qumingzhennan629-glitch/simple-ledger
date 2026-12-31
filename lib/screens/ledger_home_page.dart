import 'package:material_ui/material_ui.dart';

import '../data/expense_repository.dart';
import '../models/expense.dart';
import '../utils/date_period.dart';
import '../widgets/expense_editor_sheet.dart';
import '../widgets/period_summary_card.dart';

class LedgerHomePage extends StatefulWidget {
  const LedgerHomePage({
    super.key,
    required this.repository,
    this.clock,
  });

  final ExpenseRepository repository;
  final DateTime Function()? clock;

  @override
  State<LedgerHomePage> createState() => _LedgerHomePageState();
}

class _LedgerHomePageState extends State<LedgerHomePage> {
  LedgerPeriod _period = LedgerPeriod.day;
  late DateTime _anchorDate;
  List<Expense> _expenses = const [];
  bool _loading = true;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _anchorDate = startOfDay(_now);
    _loadExpenses();
  }

  Future<void> _loadExpenses() async {
    setState(() => _loading = true);
    final range = periodRange(_period, _anchorDate);
    final items = await widget.repository.getExpensesInRange(
      range.start,
      range.endExclusive,
    );
    if (!mounted) return;
    setState(() {
      _expenses = items;
      _loading = false;
    });
  }

  void _setPeriod(LedgerPeriod next) {
    if (_period == next) return;
    setState(() {
      _period = next;
    });
    _loadExpenses();
  }

  void _shift(int delta) {
    setState(() {
      _anchorDate = shiftPeriod(_period, _anchorDate, delta);
    });
    _loadExpenses();
  }

  void _jumpToToday() {
    setState(() {
      _anchorDate = startOfDay(_now);
    });
    _loadExpenses();
  }

  Future<void> _pickAnchorDate() async {
    final now = _now;
    final picked = await showDatePicker(
      context: context,
      initialDate: _anchorDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5, 12, 31),
      helpText: '选择查看日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked != null) {
      setState(() {
        _anchorDate = startOfDay(picked);
      });
      _loadExpenses();
    }
  }

  Future<void> _openEditor({Expense? existing}) async {
    final defaultDate = existing?.spentAt ??
        (isCurrentPeriod(_period, _anchorDate, _now) ? _now : _anchorDate);

    final result = await showModalBottomSheet<ExpenseEditorResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => ExpenseEditorSheet(
        initialExpense: existing,
        defaultDate: defaultDate,
      ),
    );

    if (result == null) return;

    if (result.deleted && existing?.id != null) {
      await _deleteWithUndo(existing!);
      return;
    }

    final saved = result.expense;
    if (saved == null) return;

    if (existing == null) {
      await widget.repository.addExpense(saved);
    } else {
      await widget.repository.updateExpense(saved);
    }
    await _loadExpenses();
  }

  Future<void> _deleteWithUndo(Expense expense) async {
    final id = expense.id;
    if (id == null) return;
    await widget.repository.deleteExpense(id);
    await _loadExpenses();

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text('已删除「${expense.title}」${formatCurrency(expense.amountCents)}'),
        action: SnackBarAction(
          label: '撤销',
          onPressed: () async {
            await widget.repository.addExpense(expense.copyWith(id: null));
            await _loadExpenses();
          },
        ),
      ),
    );
  }

  List<_DayGroup> _groupByDay(List<Expense> items) {
    final Map<DateTime, List<Expense>> map = {};
    for (final item in items) {
      final day = startOfDay(item.spentAt);
      map.putIfAbsent(day, () => []).add(item);
    }
    final days = map.keys.toList()..sort((a, b) => b.compareTo(a));
    return days.map((day) {
      final list = map[day]!;
      final total = list.fold<int>(0, (sum, e) => sum + e.amountCents);
      return _DayGroup(day: day, expenses: list, totalCents: total);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final now = _now;
    final range = periodRange(_period, _anchorDate);
    final onCurrent = isCurrentPeriod(_period, _anchorDate, now);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '简记',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (!onCurrent)
            TextButton(
              onPressed: _jumpToToday,
              child: Text(
                switch (_period) {
                  LedgerPeriod.day => '回今天',
                  LedgerPeriod.week => '回本周',
                  LedgerPeriod.month => '回本月',
                },
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<LedgerPeriod>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: LedgerPeriod.day,
                    label: Text('按日'),
                  ),
                  ButtonSegment(
                    value: LedgerPeriod.week,
                    label: Text('按周'),
                  ),
                  ButtonSegment(
                    value: LedgerPeriod.month,
                    label: Text('按月'),
                  ),
                ],
                selected: {_period},
                onSelectionChanged: (selection) {
                  _setPeriod(selection.first);
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Row(
              children: [
                IconButton(
                  key: const Key('prev_period_button'),
                  tooltip: '上一时段',
                  onPressed: () => _shift(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _pickAnchorDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatPeriodTitle(_period, _anchorDate, now),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_drop_down,
                            size: 20,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('next_period_button'),
                  tooltip: '下一时段',
                  onPressed: () => _shift(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          PeriodSummaryCard(
            period: _period,
            range: range,
            expenses: _expenses,
            now: now,
            onSelectDay: (day) {
              setState(() {
                _period = LedgerPeriod.day;
                _anchorDate = startOfDay(day);
              });
              _loadExpenses();
            },
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _expenses.isEmpty
                    ? _EmptyState(
                        period: _period,
                        onAdd: () => _openEditor(),
                      )
                    : _buildExpenseList(now),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_expense_fab'),
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('记一笔'),
      ),
    );
  }

  Widget _buildExpenseList(DateTime now) {
    if (_period == LedgerPeriod.day) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: _expenses.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) => _buildExpenseTile(_expenses[index]),
      );
    }

    final groups = _groupByDay(_expenses);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: groups.length,
      itemBuilder: (context, groupIdx) {
        final group = groups[groupIdx];
        final theme = Theme.of(context);
        final colors = theme.colorScheme;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(
                top: groupIdx == 0 ? 4 : 14,
                bottom: 6,
                left: 4,
                right: 4,
              ),
              child: Row(
                children: [
                  Text(
                    formatDateHeader(group.day, now),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formatCurrency(group.totalCents),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              color: colors.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (int i = 0; i < group.expenses.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                    _buildExpenseTile(group.expenses[i]),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildExpenseTile(Expense expense) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Dismissible(
      key: ValueKey('expense_${expense.id ?? expense.hashCode}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        color: colors.errorContainer,
        child: Icon(Icons.delete_outline, color: colors.onErrorContainer),
      ),
      onDismissed: (_) => _deleteWithUndo(expense),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        title: Text(
          expense.title,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Text(
          formatTime(expense.spentAt),
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        trailing: Text(
          formatCurrency(expense.amountCents),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        onTap: () => _openEditor(existing: expense),
      ),
    );
  }
}

class _DayGroup {
  const _DayGroup({
    required this.day,
    required this.expenses,
    required this.totalCents,
  });

  final DateTime day;
  final List<Expense> expenses;
  final int totalCents;
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.period,
    required this.onAdd,
  });

  final LedgerPeriod period;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hint = switch (period) {
      LedgerPeriod.day => '这一天还没有支出记录',
      LedgerPeriod.week => '这一周还没有支出记录',
      LedgerPeriod.month => '这一月还没有支出记录',
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 52,
              color: colors.outline,
            ),
            const SizedBox(height: 12),
            Text(
              hint,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.tonalIcon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('记第一笔'),
            ),
          ],
        ),
      ),
    );
  }
}
