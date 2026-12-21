import 'package:flutter_test/flutter_test.dart';
import 'package:spring_autumn/Model/loan.dart';
import 'package:spring_autumn/Database/graph_report.dart';
import 'package:spring_autumn/Database/savings_store.dart';
import 'package:spring_autumn/Widgets/Transaction/smart_period.dart';

void main() {
  final start = DateTime(2025, 1, 31);
  int day(int n) => DateTime(2025, 1, 31 + n).millisecondsSinceEpoch;
  Loan agreement(
    String rate,
    int fee,
    List<(int, double)> payments, {
    int? written,
    int today = 60,
  }) => Loan(
    {
      'id': 'test',
      'amount': 1000.0,
      'type': 'expense',
      'transaction_timestamp': day(0),
      'fee': fee,
      'rate': rate,
      'cadence': 'monthly',
      'written': written,
    },
    [
      for (final (n, value) in payments)
        {'id': 'p$n', 'transaction_timestamp': day(n), 'amount': value},
    ],
    asOf: DateTime.fromMillisecondsSinceEpoch(day(today)),
  );
  for (final lent in [true, false]) {
    test('Partial repayment and three more advances, lent=$lent', () {
      final direction = lent ? 'expense' : 'income';
      final l = Loan(
        {
          'id': 'root',
          'type': direction,
          'amount': 1000,
          'rate': 'free',
          'fee': 0,
          'transaction_timestamp': day(0),
          'cadence': 'monthly',
        },
        [
          {
            'id': 'pay',
            'type': lent ? 'income' : 'expense',
            'amount': 400,
            'transaction_timestamp': day(1),
          },
          for (final n in [2, 3, 4])
            {
              'id': 'a$n',
              'type': direction,
              'amount': 100 * n,
              'transaction_timestamp': day(n),
            },
        ],
        asOf: DateTime.fromMillisecondsSinceEpoch(day(5)),
      );
      expect(l.balances.values, [100000, 60000, 80000, 110000, 150000]);
      expect(l.remaining, 150000);
      expect(l.principal, 190000);
      expect(l.paid, 40000);
      expect(l.nextDue, DateTime(2025, 3, 31));
    });
  }
  test(
    'Extra advances start accruing on their own date and never repeat a fixed fee',
    () {
      Loan run(String rate, int fee) => Loan(
        {
          'id': 'root',
          'type': 'expense',
          'amount': 1000,
          'rate': rate,
          'fee': fee,
          'transaction_timestamp': day(0),
        },
        [
          {
            'id': 'add',
            'type': 'expense',
            'amount': 500,
            'transaction_timestamp': day(30),
          },
        ],
        asOf: DateTime.fromMillisecondsSinceEpoch(day(60)),
      );
      expect(run('fixed', 1000).interest, 1000);
      expect(run('annual', 3650).interest, 7500);
      expect(run('reducing', 3650).interest, 7500);
      expect(run('monthly', 100).interest, 2500);
    },
  );
  test('Month end, partial repayment and settlement', () {
    expect(agreement('free', 0, []).nextDue, DateTime(2025, 2, 28));
    expect(agreement('free', 0, [], today: 29).overdue, isTrue);
    expect(agreement('free', 0, [(28, 200)], today: 29).overdue, isFalse);
    final l = agreement('fixed', 5000, [(30, 200)]);
    expect(l.interestPaid, 5000);
    expect(l.remaining, 85000);
    expect(l.nextDue, DateTime(2025, 3, 31));
    expect(agreement('fixed', 5000, [(30, 200), (31, 850)]).nextDue, isNull);
    expect(agreement('free', 0, [(30, 200)], written: day(42)).remaining, 0);
  });
  test('Interest first, no compounding, reducing principal and validation', () {
    expect(agreement('annual', 3650, [(30, 530)]).interest, 3000);
    expect(agreement('reducing', 3650, [(30, 530)]).interest, 1500);
    expect(agreement('monthly', 100, []).interest, 2000);
    expect(
      () => agreement('free', 0, [(1, 1000.01)]),
      throwsA(isA<MoneyError>()),
    );
    expect(() => agreement('free', 0, [(-1, 1)]), throwsA(isA<MoneyError>()));
  });
  test('Loan principal affects cash only, paid interest increases worth', () {
    final r = GraphReport(null, opening: 1000);
    r.add({'bucket': 1, 'total': 0, 'type': 'expense', 'principal': 1000});
    r.add({
      'bucket': 2,
      'total': 10,
      'type': 'income',
      'principal': 100,
      'interest': 10,
      'account': 'Cash',
    });
    expect(r.cumulative(), {1: 0, 2: 110});
    expect(r.outstanding, {1: 1000, 2: 900});
    expect(r.worth, {1: 1000, 2: 1010});
    expect(r.interest, {'Received': 10});
    r.adjustments[3] = -900;
    expect(r.worth[3], 110);
  });
  test('All time override outlasts updates and resets next month', () {
    final f = SmartFilter();
    f.configure(start, 'Smart monthly');
    expect(f.value, isNull);
    f.found(start);
    expect(f.value!.date, start);
    f.value = null;
    f.found(start);
    expect(f.value, isNull);
    final next = DateTime(2025, 2);
    f.configure(next, 'Smart monthly');
    f.found(start);
    expect(f.value, isNull);
    f.found(next);
    expect(f.value!.date, next);
    f.dispose();
  });
}
