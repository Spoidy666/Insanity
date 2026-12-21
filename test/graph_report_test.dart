import 'package:flutter_test/flutter_test.dart';
import 'package:spring_autumn/Database/graph_report.dart';
import 'package:spring_autumn/Widgets/Graphs/graph_layout.dart';
import 'package:spring_autumn/Model/transaction_model.dart';

void main() {
  test('Flow includes missing months and separates reserves from balances', () {
    final report = GraphReport(null, opening: 250, savedBefore: 45);
    void record(String type, int bucket, double total, {int recurring = 0}) {
      report.add({
        'type': type,
        'bucket': bucket,
        'total': total,
        'is_recurring': recurring,
        'category_id': 'food',
        'account': 'Main',
        'method': 'upi',
      });
    }

    record('income', 100, 500);
    record('expense', 100, 55, recurring: 1);
    record('expense', 102, 70);
    report.savings.addAll({100: 100, 102: -10});
    expect(report.flow, {100: 445, 101: 0, 102: -70});
    expect(report.cumulative(), {100: 695, 101: 695, 102: 625});
    expect(report.cumulative(saving: true), {100: 145, 101: 145, 102: 135});
    expect(report.saved, 135);
    expect(report.methods, {'UPI': 125});
    expect(report.expenseAccounts, {'Main': 125});
    expect(report.incomeAccounts, {'Main': 500});
    expect(report.recurrence, {'Recurring': 55, 'Other': 70});
    expect(report.categories['food'], {100: 55, 102: 70});
    expect(
      GraphReport(
        DateFilter(DateTime(2024, 2), DateFilterMode.month),
      ).buckets().length,
      29,
    );
    expect(
      GraphReport(
        DateFilter(DateTime(2024, 2), DateFilterMode.day),
      ).buckets().length,
      24,
    );
  });

  test(
    'Chart visibility and order are per tab and tolerate stale preferences',
    () {
      final layout = GraphLayout(
        '{"expenses":["calendar","-share","calendar","removed"]}',
      );
      final loaded = GraphLayout(layout.encode());
      expect(loaded.visible(GraphTab.expenses).first, GraphKind.calendar);
      expect(
        loaded.visible(GraphTab.expenses),
        isNot(contains(GraphKind.share)),
      );
      expect(loaded.visible(GraphTab.income).first, GraphKind.share);
      expect(
        loaded.order[GraphTab.expenses]!.length,
        GraphTab.expenses.defaults.length,
      );
      expect(
        GraphLayout('bad').visible(GraphTab.overview),
        GraphTab.overview.defaults,
      );
    },
  );
}
