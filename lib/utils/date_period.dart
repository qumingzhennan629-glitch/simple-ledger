enum LedgerPeriod {
  day,
  week,
  month,
}

class DateRange {
  const DateRange({
    required this.start,
    required this.endExclusive,
  });

  final DateTime start;
  final DateTime endExclusive;

  DateTime get endInclusive => endExclusive.subtract(const Duration(days: 1));

  int get dayCount => endExclusive.difference(start).inDays;
}

const List<String> _weekdayLabels = [
  '周一',
  '周二',
  '周三',
  '周四',
  '周五',
  '周六',
  '周日',
];

DateTime startOfDay(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime startOfWeek(DateTime date) {
  final day = startOfDay(date);
  return day.subtract(Duration(days: day.weekday - DateTime.monday));
}

DateTime startOfMonth(DateTime date) => DateTime(date.year, date.month, 1);

DateRange periodRange(LedgerPeriod period, DateTime anchor) {
  switch (period) {
    case LedgerPeriod.day:
      final start = startOfDay(anchor);
      return DateRange(
        start: start,
        endExclusive: DateTime(start.year, start.month, start.day + 1),
      );
    case LedgerPeriod.week:
      final start = startOfWeek(anchor);
      return DateRange(
        start: start,
        endExclusive: DateTime(start.year, start.month, start.day + 7),
      );
    case LedgerPeriod.month:
      final start = startOfMonth(anchor);
      return DateRange(
        start: start,
        endExclusive: DateTime(start.year, start.month + 1, 1),
      );
  }
}

DateTime shiftPeriod(LedgerPeriod period, DateTime anchor, int delta) {
  final day = startOfDay(anchor);
  switch (period) {
    case LedgerPeriod.day:
      return DateTime(day.year, day.month, day.day + delta);
    case LedgerPeriod.week:
      return DateTime(day.year, day.month, day.day + delta * 7);
    case LedgerPeriod.month:
      final targetMonthStart = DateTime(day.year, day.month + delta, 1);
      final daysInTargetMonth = DateTime(
        targetMonthStart.year,
        targetMonthStart.month + 1,
        0,
      ).day;
      final clampedDay =
          day.day > daysInTargetMonth ? daysInTargetMonth : day.day;
      return DateTime(
        targetMonthStart.year,
        targetMonthStart.month,
        clampedDay,
      );
  }
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool isCurrentPeriod(LedgerPeriod period, DateTime anchor, DateTime now) {
  final range = periodRange(period, anchor);
  final today = startOfDay(now);
  return !today.isBefore(range.start) && today.isBefore(range.endExclusive);
}

String weekdayLabel(DateTime date) => _weekdayLabels[date.weekday - 1];

String formatPeriodTitle(LedgerPeriod period, DateTime anchor, DateTime now) {
  final today = startOfDay(now);
  final target = startOfDay(anchor);

  switch (period) {
    case LedgerPeriod.day:
      if (isSameDay(target, today)) {
        return '今天 · ${target.month}月${target.day}日';
      }
      final yesterday = DateTime(today.year, today.month, today.day - 1);
      if (isSameDay(target, yesterday)) {
        return '昨天 · ${target.month}月${target.day}日';
      }
      final yearPrefix = target.year == today.year ? '' : '${target.year}年';
      return '$yearPrefix${target.month}月${target.day}日 ${weekdayLabel(target)}';

    case LedgerPeriod.week:
      final range = periodRange(LedgerPeriod.week, target);
      final start = range.start;
      final end = range.endInclusive;
      final span = '${start.month}/${start.day} - ${end.month}/${end.day}';
      if (isCurrentPeriod(LedgerPeriod.week, target, today)) {
        return '本周 · $span';
      }
      final yearPrefix = start.year == today.year ? '' : '${start.year}年 ';
      return '$yearPrefix$span';

    case LedgerPeriod.month:
      final label = '${target.year}年${target.month}月';
      if (isCurrentPeriod(LedgerPeriod.month, target, today)) {
        return '本月 · $label';
      }
      return label;
  }
}

String formatDateHeader(DateTime date, DateTime now) {
  final today = startOfDay(now);
  final target = startOfDay(date);
  final base = '${target.month}月${target.day}日';
  if (isSameDay(target, today)) {
    return '$base 今天';
  }
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  if (isSameDay(target, yesterday)) {
    return '$base 昨天';
  }
  return '$base ${weekdayLabel(target)}';
}

String formatTime(DateTime dateTime) {
  final hh = dateTime.hour.toString().padLeft(2, '0');
  final mm = dateTime.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

String formatCurrency(int amountCents) {
  final isNegative = amountCents < 0;
  final absCents = amountCents.abs();
  final yuan = absCents ~/ 100;
  final cents = (absCents % 100).toString().padLeft(2, '0');
  return '${isNegative ? '-' : ''}¥$yuan.$cents';
}

String formatPlainAmount(int amountCents) {
  final absCents = amountCents.abs();
  final yuan = absCents ~/ 100;
  final cents = absCents % 100;
  if (cents == 0) {
    return '$yuan';
  }
  if (cents % 10 == 0) {
    return '$yuan.${cents ~/ 10}';
  }
  return '$yuan.${cents.toString().padLeft(2, '0')}';
}

/// Parses a decimal string like "12.5" or "100" into integer cents.
/// Returns null if the input is invalid or <= 0.
int? parseAmountToCents(String raw) {
  final trimmed = raw.trim().replaceAll(',', '');
  if (trimmed.isEmpty) {
    return null;
  }
  final regex = RegExp(r'^\d+(\.\d{1,2})?$');
  if (!regex.hasMatch(trimmed)) {
    return null;
  }
  final parts = trimmed.split('.');
  final yuan = int.tryParse(parts[0]);
  if (yuan == null) {
    return null;
  }
  int cents = 0;
  if (parts.length == 2) {
    final frac = parts[1].padRight(2, '0');
    cents = int.tryParse(frac) ?? 0;
  }
  final total = yuan * 100 + cents;
  if (total <= 0) {
    return null;
  }
  return total;
}
