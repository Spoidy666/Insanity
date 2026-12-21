import 'dart:math';
import 'savings.dart';
import '../Database/savings_store.dart' show requireMoney;

enum LoanRate {
  free('No interest'),
  fixed('Fixed amount'),
  annual('Simple annual %'),
  monthly('Simple monthly %'),
  reducing('Reducing balance · annual %');

  const LoanRate(this.title);
  final String title;
}

DateTime loanDate(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);
int loanCents(RowData row) => ((row['amount'] as num) * 100).round();

/// Principal and charges are in hundredths. Percentage rates use basis points.
/// Carry fractional charges across instalments instead of rounding each day.
class Loan {
  final RowData row;
  final List<RowData> movements;
  // An advance follows the original cash direction. Repayments reverse it.
  bool advance(RowData entry) =>
      entry['type'] != null && entry['type'] == row['type'];
  late final payments = movements.where((entry) => !advance(entry)).toList();
  final Map<String, int> balances = {};
  final Map<String, int> charges = {};
  final DateTime today;
  int principal = 0;
  late final DateTime start = loanDate(row['transaction_timestamp'] as int);
  late final DateTime? due = row['due'] == null
      ? null
      : loanDate(row['due'] as int);
  late final LoanRate rate = LoanRate.values.byName(row['rate'] as String);
  late final int fee = row['fee'] as int;
  String get id => row['id'] as String;
  String get person => row['person'] as String;
  String get name => row['name'] as String;
  bool get bank => row['bank'] == 1;
  bool get lent => row['type'] == 'expense';
  bool get writtenOff => row['written'] != null;
  bool get archived => row['archived'] == 1;
  int outstanding = 0, interest = 0, paid = 0, interestPaid = 0;
  int get remaining => writtenOff ? 0 : outstanding + interest;
  bool get overdue => nextDue != null && daysBetween(nextDue!, today) > 0;
  String get status => writtenOff
      ? 'Written off'
      : remaining == 0
      ? 'Settled'
      : overdue
      ? 'Overdue'
      : paid > 0
      ? 'Partially repaid'
      : 'Active';

  DateTime? get nextDue {
    if (remaining == 0) return null;
    final cadence = row['cadence'] as String?;
    if (cadence == null || cadence == 'once') return due;
    final step = payments.length + 1;
    final next = cadence == 'weekly'
        ? DateTime(start.year, start.month, start.day + step * 7)
        : DateTime(
            start.year,
            start.month + step,
            min(start.day, DateTime(start.year, start.month + step + 1, 0).day),
          );
    return due != null && due!.isBefore(next) ? due : next;
  }

  Loan(this.row, this.movements, {DateTime? asOf})
    : today = asOf ?? DateTime.now() {
    outstanding = principal = loanCents(row);
    requireMoney(
      principal > 0 && fee >= 0,
      'Check the loan amount or interest.',
    );
    requireMoney(
      due == null || daysBetween(start, due!) >= 0,
      'Due date precedes the loan.',
    );
    var cursor = start;
    var accrued = rate == LoanRate.fixed ? fee.toDouble() : 0.0;
    void accrue(DateTime at) {
      final days = daysBetween(cursor, at);
      if (days > 0 &&
          outstanding > 0 &&
          rate != LoanRate.free &&
          rate != LoanRate.fixed) {
        final base = rate == LoanRate.reducing ? outstanding : principal;
        accrued +=
            base * (fee / 10000) * days / (rate == LoanRate.monthly ? 30 : 365);
      }
      interest = accrued.round() - interestPaid;
      cursor = at;
    }

    accrue(start);
    balances[id] = outstanding + interest;
    for (final p in movements) {
      final at = loanDate(p['transaction_timestamp'] as int);
      requireMoney(!at.isBefore(cursor), 'An entry cannot precede the loan.');
      accrue(at);
      final amount = loanCents(p);
      if (advance(p)) {
        requireMoney(amount > 0, 'Enter a positive amount.');
        principal += amount;
        outstanding += amount;
        charges[p['id'] as String] = 0;
        balances[p['id'] as String] = outstanding + interest;
        continue;
      }
      requireMoney(
        amount > 0 && amount <= outstanding + interest,
        'Repayment exceeds the amount owed on this date.',
      );
      final charge = min(amount, interest);
      charges[p['id'] as String] = charge;
      interestPaid += charge;
      outstanding -= amount - charge;
      paid += amount;
      balances[p['id'] as String] = outstanding + interest;
    }
    accrue(writtenOff ? loanDate(row['written'] as int) : today);
  }
}
