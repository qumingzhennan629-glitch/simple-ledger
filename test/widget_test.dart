import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_ledger/data/expense_repository.dart';
import 'package:simple_ledger/main.dart';
import 'package:simple_ledger/models/expense.dart';
import 'package:simple_ledger/utils/date_period.dart';

void main() {
  group('date_period utilities', () {
    test('parseAmountToCents parses valid amounts and rejects invalid ones', () {
      expect(parseAmountToCents('12'), 1200);
      expect(parseAmountToCents('12.5'), 1250);
      expect(parseAmountToCents('12.05'), 1205);
      expect(parseAmountToCents('0.01'), 1);
      expect(parseAmountToCents('0'), isNull);
      expect(parseAmountToCents('0.00'), isNull);
      expect(parseAmountToCents('-5'), isNull);
      expect(parseAmountToCents('12.345'), isNull);
      expect(parseAmountToCents('abc'), isNull);
    });

    test('periodRange computes day, week (Mon-Sun), and month accurately', () {
      // 2026-12-29 is Tuesday
      final anchor = DateTime(2026, 12, 29, 15, 30);

      final dayRange = periodRange(LedgerPeriod.day, anchor);
      expect(dayRange.start, DateTime(2026, 12, 29));
      expect(dayRange.endExclusive, DateTime(2026, 12, 30));
      expect(dayRange.dayCount, 1);

      final weekRange = periodRange(LedgerPeriod.week, anchor);
      expect(weekRange.start, DateTime(2026, 12, 28)); // Monday
      expect(weekRange.endExclusive, DateTime(2027, 1, 4)); // Next Monday
      expect(weekRange.dayCount, 7);

      final monthRange = periodRange(LedgerPeriod.month, anchor);
      expect(monthRange.start, DateTime(2026, 12, 1));
      expect(monthRange.endExclusive, DateTime(2027, 1, 1));
      expect(monthRange.dayCount, 31);
    });

    test('shiftPeriod clamps month-end dates properly', () {
      final jan31 = DateTime(2026, 1, 31);
      expect(shiftPeriod(LedgerPeriod.month, jan31, 1), DateTime(2026, 2, 28));
    });
  });

  group('SimpleLedgerApp widget flow', () {
    testWidgets('adds an expense and displays totals across day, week, and month',
        (tester) async {
      final fixedNow = DateTime(2026, 12, 29, 12, 0);
      final repo = InMemoryExpenseRepository([
        // Same week (Monday 2026-12-28)
        Expense(
          id: 1,
          title: '地铁',
          amountCents: 600,
          spentAt: DateTime(2026, 12, 28, 8, 30),
          createdAt: DateTime(2026, 12, 28, 8, 30),
        ),
        // Same month, earlier week (2026-12-10)
        Expense(
          id: 2,
          title: '买菜',
          amountCents: 4550,
          spentAt: DateTime(2026, 12, 10, 18, 0),
          createdAt: DateTime(2026, 12, 10, 18, 0),
        ),
      ]);

      await tester.pumpWidget(
        SimpleLedgerApp(
          repository: repo,
          clock: () => fixedNow,
        ),
      );
      await tester.pumpAndSettle();

      // Day view initially empty for 2026-12-29
      expect(find.text('¥0.00'), findsOneWidget);
      expect(find.text('这一天还没有支出记录'), findsOneWidget);

      // Add a new expense via FAB
      await tester.tap(find.byKey(const Key('add_expense_fab')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('amount_field')), '28.5');
      await tester.enterText(find.byKey(const Key('title_field')), '午饭');
      await tester.tap(find.byKey(const Key('save_expense_button')));
      await tester.pumpAndSettle();

      // Day view now shows 午饭 ¥28.50
      expect(find.text('午饭'), findsOneWidget);
      expect(find.text('¥28.50'), findsWidgets);

      // Switch to Week view: 28.50 + 6.00 = 34.50
      await tester.tap(find.text('按周'));
      await tester.pumpAndSettle();
      expect(find.text('¥34.50'), findsOneWidget);
      expect(find.text('地铁'), findsOneWidget);
      expect(find.text('午饭'), findsOneWidget);

      // Switch to Month view: 34.50 + 45.50 = 80.00
      await tester.tap(find.text('按月'));
      await tester.pumpAndSettle();
      expect(find.text('¥80.00'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('买菜'), 200);
      expect(find.text('买菜'), findsOneWidget);
    });
  });
}
