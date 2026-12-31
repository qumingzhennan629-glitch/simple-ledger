import 'package:material_ui/material_ui.dart';

import '../models/expense.dart';
import '../utils/date_period.dart';

class PeriodSummaryCard extends StatelessWidget {
  const PeriodSummaryCard({
    super.key,
    required this.period,
    required this.range,
    required this.expenses,
    required this.now,
    this.onSelectDay,
  });

  final LedgerPeriod period;
  final DateRange range;
  final List<Expense> expenses;
  final DateTime now;
  final ValueChanged<DateTime>? onSelectDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final totalCents = expenses.fold<int>(0, (sum, e) => sum + e.amountCents);
    final count = expenses.length;

    final periodLabel = switch (period) {
      LedgerPeriod.day => '当日支出',
      LedgerPeriod.week => '本周支出',
      LedgerPeriod.month => '本月支出',
    };

    final elapsedDays = _elapsedDaysInRange();
    final avgCents = elapsedDays > 0 ? (totalCents / elapsedDays).round() : 0;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      elevation: 0,
      color: colors.primaryContainer.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: colors.primary.withValues(alpha: 0.14),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  periodLabel,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '共 $count 笔',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              formatCurrency(totalCents),
              style: theme.textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
                letterSpacing: -0.5,
              ),
            ),
            if (period != LedgerPeriod.day) ...[
              const SizedBox(height: 4),
              Text(
                '日均 ${formatCurrency(avgCents)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              if (period == LedgerPeriod.week)
                _WeekBarChart(
                  range: range,
                  expenses: expenses,
                  now: now,
                  onSelectDay: onSelectDay,
                )
              else
                _MonthWeeklyBarChart(
                  range: range,
                  expenses: expenses,
                ),
            ],
          ],
        ),
      ),
    );
  }

  int _elapsedDaysInRange() {
    if (period == LedgerPeriod.day) {
      return 1;
    }
    final today = startOfDay(now);
    if (today.isBefore(range.start)) {
      return range.dayCount;
    }
    if (!today.isBefore(range.endExclusive)) {
      return range.dayCount;
    }
    return today.difference(range.start).inDays + 1;
  }
}

class _WeekBarChart extends StatelessWidget {
  const _WeekBarChart({
    required this.range,
    required this.expenses,
    required this.now,
    this.onSelectDay,
  });

  final DateRange range;
  final List<Expense> expenses;
  final DateTime now;
  final ValueChanged<DateTime>? onSelectDay;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    const labels = ['一', '二', '三', '四', '五', '六', '日'];

    final totals = List<int>.filled(7, 0);
    for (final e in expenses) {
      final idx = startOfDay(e.spentAt).difference(range.start).inDays;
      if (idx >= 0 && idx < 7) {
        totals[idx] += e.amountCents;
      }
    }
    final maxVal = totals.fold<int>(0, (m, v) => v > m ? v : m);
    final today = startOfDay(now);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(7, (i) {
        final day = DateTime(
          range.start.year,
          range.start.month,
          range.start.day + i,
        );
        final isToday = isSameDay(day, today);
        final ratio = maxVal > 0 ? totals[i] / maxVal : 0.0;
        final barHeight = totals[i] > 0 ? (6.0 + ratio * 38.0) : 4.0;

        return Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onSelectDay == null ? null : () => onSelectDay!(day),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 46,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 14,
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: totals[i] > 0
                              ? (isToday
                                  ? colors.primary
                                  : colors.primary.withValues(alpha: 0.55))
                              : colors.outlineVariant.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[i],
                    style: textTheme.labelSmall?.copyWith(
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                      color: isToday
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _MonthWeeklyBarChart extends StatelessWidget {
  const _MonthWeeklyBarChart({
    required this.range,
    required this.expenses,
  });

  final DateRange range;
  final List<Expense> expenses;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final bucketCount = ((range.dayCount - 1) ~/ 7) + 1;
    final totals = List<int>.filled(bucketCount, 0);
    for (final e in expenses) {
      final dayOffset = startOfDay(e.spentAt).difference(range.start).inDays;
      final bucket = dayOffset ~/ 7;
      if (bucket >= 0 && bucket < bucketCount) {
        totals[bucket] += e.amountCents;
      }
    }
    final maxVal = totals.fold<int>(0, (m, v) => v > m ? v : m);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(bucketCount, (i) {
        final ratio = maxVal > 0 ? totals[i] / maxVal : 0.0;
        final barHeight = totals[i] > 0 ? (6.0 + ratio * 38.0) : 4.0;
        final startDay = i * 7 + 1;
        final endDay = ((i + 1) * 7).clamp(1, range.dayCount);

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 46,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 18,
                      height: barHeight,
                      decoration: BoxDecoration(
                        color: totals[i] > 0
                            ? colors.primary.withValues(alpha: 0.72)
                            : colors.outlineVariant.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$startDay-$endDay日',
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
