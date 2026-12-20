import 'dart:math';

enum Frequency { daily, weekly, monthly }

enum GoalStatus { active, paused, completed, archived }

enum AccountKind { cash, bank, wallet }

typedef RowData = Map<String, Object?>;
DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
int daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

class Goal {
  final String id, name, icon;
  final int? target, installment;
  final DateTime start;
  final DateTime? deadline;
  final Frequency frequency;
  final GoalStatus status;
  final int saved;
  const Goal({
    required this.id,
    required this.name,
    required this.icon,
    required this.start,
    this.target,
    this.installment,
    this.deadline,
    this.frequency = Frequency.monthly,
    this.status = GoalStatus.active,
    this.saved = 0,
  });
  factory Goal.read(RowData r) => Goal(
    id: r['id'] as String,
    name: r['name'] as String,
    icon: r['icon'] as String,
    target: r['target'] as int?,
    installment: r['installment'] as int?,
    saved: r['saved'] as int,
    start: DateTime.parse(r['start'] as String),
    deadline: DateTime.tryParse(r['deadline'] as String? ?? ''),
    frequency: Frequency.values.byName(r['frequency'] as String),
    status: GoalStatus.values.byName(r['status'] as String),
  );
  RowData get fields => {
    'name': name.trim(),
    'icon': icon,
    'target': target,
    'installment': installment,
    'start': start.toIso8601String(),
    'deadline': deadline?.toIso8601String(),
    'frequency': frequency.name,
    'status': status.name,
  };
  bool get reached => target != null && saved >= target!;
  int? get remaining => target == null ? null : max(0, target! - saved);
  double get progress => target == null ? 0 : (saved / target!).clamp(0.0, 1.0);
  // Anchor each month independently so January 31 does not drift after February.
  DateTime boundary(int i) {
    if (frequency != Frequency.monthly)
      return DateTime(
        start.year,
        start.month,
        start.day + i * (frequency == Frequency.daily ? 1 : 7),
      );
    return DateTime(
      start.year,
      start.month + i,
      min(start.day, DateTime(start.year, start.month + i + 1, 0).day),
    );
  }

  int period(DateTime date) {
    if (frequency != Frequency.monthly)
      return max(
        0,
        daysBetween(start, date) ~/ (frequency == Frequency.daily ? 1 : 7),
      );
    final i = (date.year - start.year) * 12 + date.month - start.month;
    return max(0, boundary(i).isAfter(date) ? i - 1 : i);
  }

  DateTime due(int i) {
    final next = boundary(i + 1);
    return DateTime(next.year, next.month, next.day - 1);
  }

  SavingPlan? plan(DateTime now, int currentNet) {
    if (status != GoalStatus.active ||
        reached ||
        (deadline == null && installment == null))
      return null;
    final today = dayOnly(now), i = period(today);
    final left = remaining;
    if (deadline != null && left != null) {
      final slots = max(1, period(deadline!) - i + 1);
      final amount = max(0, ((left + currentNet) / slots).ceil() - currentNet);
      final next = amount == 0 ? i + 1 : i;
      final end = due(next);
      return SavingPlan(
        amount == 0 ? (left / max(1, slots - 1)).ceil() : min(left, amount),
        end.isAfter(deadline!) ? deadline! : end,
        deadline,
      );
    }
    final fixed = installment!;
    final pending = max(0, fixed - currentNet);
    final next = i + (pending == 0 ? 1 : 0);
    final amount = pending == 0 ? fixed : pending;
    final more = left == null ? 0 : (max(0, left - amount) / fixed).ceil();
    return SavingPlan(
      left == null ? amount : min(left, amount),
      due(next),
      left == null ? null : due(next + more),
    );
  }
}

class SavingPlan {
  final int amount;
  final DateTime due;
  final DateTime? completion;
  const SavingPlan(this.amount, this.due, this.completion);
}

class Account {
  final String id, name, icon;
  final AccountKind kind;
  final int balance, reserved, opening;
  final bool archived;
  const Account(
    this.id,
    this.name,
    this.icon,
    this.kind,
    this.balance,
    this.reserved,
    this.opening, [
    this.archived = false,
  ]);
  int get available => balance - reserved;
  factory Account.read(RowData row) => Account(
    row['id'] as String,
    row['name'] as String,
    row['icon'] as String,
    AccountKind.values.byName(row['kind'] as String),
    row['balance'] as int,
    row['reserved'] as int,
    row['opening'] as int,
    row['archived'] == 1,
  );
}

class Overview {
  final List<Account> accounts;
  final List<Goal> goals;
  final Map<String, int> allocations;
  final Map<String, int> periodNet;
  final DateTime today;
  Overview(
    this.accounts,
    this.goals,
    this.allocations,
    this.periodNet,
    this.today,
  );
  int get reserved => accounts.fold(0, (n, a) => n + a.reserved);
  int get total => accounts.fold(0, (n, a) => n + a.balance);
  int allocated(String goal, String account) =>
      allocations['$goal/$account'] ?? 0;
  SavingPlan? plan(Goal g) => g.plan(today, periodNet[g.id] ?? 0);
}
