part of 'savings_page.dart';

enum _Action { goal, account, transfer, deposit, withdraw }

enum _Strategy { flexible, deadline, contribution }

Future<void> showAddSavingSheet(BuildContext context) =>
    _form(context, _Data((d) => _Editor(_Action.goal, data: d)));
Future<void> _form(BuildContext context, Widget body) =>
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: Motion.sheet(context),
      constraints: const BoxConstraints(maxWidth: 510),
      builder: (_) => body,
    );

class _Editor extends StatefulWidget {
  final _Action action;
  final Overview? data;
  final Account? editing;
  final Goal? goal;
  final RowData? entry;
  const _Editor(this.action, {this.editing, this.data, this.goal, this.entry});
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  Goal? get old => widget.goal;
  bool get creating => old == null;
  bool get isGoal => widget.action == _Action.goal;
  bool get withdrawal => widget.action == _Action.withdraw;
  final name = TextEditingController(),
      amount = TextEditingController(),
      target = TextEditingController(),
      fixed = TextEditingController();
  late String icon;
  late Frequency frequency;
  late _Strategy strategy;
  AccountKind kind = AccountKind.bank;
  DateTime? deadline;
  String? account, destination, error;
  bool busy = false;
  String value(int? cents) =>
      cents == null ? '' : (cents / 100).toStringAsFixed(2);
  @override
  void initState() {
    super.initState();
    name.text = isGoal
        ? old?.name ?? ''
        : widget.entry?['note'] as String? ?? '';
    target.text = value(old?.target);
    fixed.text = value(old?.installment);
    amount.text = value((widget.entry?['amount'] as int?)?.abs());
    if (widget.action == _Action.deposit && widget.entry == null) {
      amount.text = value(widget.data!.plan(old!)?.amount);
    }
    frequency = old?.frequency ?? Frequency.monthly;
    deadline = old?.deadline;
    strategy = deadline != null
        ? _Strategy.deadline
        : old?.installment != null
        ? _Strategy.contribution
        : _Strategy.flexible;
    icon = old?.icon ?? (isGoal ? 'reserve' : 'bank');
    final a = widget.editing;
    if (a != null) {
      name.text = a.name;
      kind = a.kind;
      icon = a.icon;
      amount.text = value(a.opening);
    }
    account = widget.entry?['account'] as String?;
  }

  @override
  void dispose() {
    for (final t in [name, amount, target, fixed]) {
      t.dispose();
    }
    super.dispose();
  }

  int? parse(TextEditingController input, {bool optional = false}) {
    final t = input.text.trim();
    if (optional && t.isEmpty) return null;
    requireMoney(
      RegExp(r'^\d{1,12}(\.\d{1,2})?$').hasMatch(t),
      'Enter an amount with up to two decimal places.',
    );
    final parts = t.split('.');
    final cents =
        int.parse(parts.first) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
    requireMoney(cents > 0 || optional, 'Amount must be greater than zero.');
    return cents;
  }

  Goal draft() {
    final goal = Goal(
      id: old?.id ?? const Uuid().v4(),
      name: name.text.trim(),
      icon: icon,
      target: parse(target, optional: strategy != _Strategy.deadline),
      installment: strategy == _Strategy.contribution ? parse(fixed) : null,
      deadline: strategy == _Strategy.deadline ? deadline : null,
      start: old?.start ?? dayOnly(DateTime.now()),
      frequency: frequency,
      status: old?.status ?? GoalStatus.active,
      saved: old?.saved ?? parse(amount, optional: true) ?? 0,
    );
    requireMoney(
      goal.target != 0,
      'Leave the target blank for general savings.',
    );
    requireMoney(
      strategy != _Strategy.deadline || deadline != null,
      'Choose a target date.',
    );
    return goal;
  }

  Future<void> save({bool remove = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final cubit = context.read<SavingsCubit>(), store = cubit.store;
    final ledger = context.read<TransactionBloc>();
    try {
      switch (widget.action) {
        case _Action.goal:
          final goal = draft();
          await store.saveGoal(
            goal,
            create: creating,
            initial: creating ? goal.saved : 0,
            account: account,
          );
        case _Action.account:
          await store.addAccount(
            name.text,
            kind,
            icon,
            parse(amount, optional: true) ?? 0,
            id: widget.editing?.id,
          );
          await refreshAccounts();
          if (!ledger.isClosed) ledger.add(const LoadTransactions());
        case _Action.transfer:
          requireMoney(
            account != null && destination != null,
            'Choose both accounts.',
          );
          await store.transfer(account!, destination!, parse(amount)!);
        case _Action.deposit:
        case _Action.withdraw:
          requireMoney(account != null, 'Choose an account.');
          final cents = remove
              ? widget.entry!['amount'] as int
              : parse(amount)! * (withdrawal ? -1 : 1);
          await store.record(
            old!.id,
            account!,
            cents,
            name.text,
            edit: widget.entry?['id'] as int?,
            remove: remove,
          );
      }
      cubit.refresh();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e is MoneyError
              ? e.message
              : 'Could not save changes. Please try again.';
        });
      }
    }
  }

  Widget field(
    TextEditingController controller,
    String label, {
    bool numeric = true,
  }) => TextField(
    controller: controller,
    onChanged: (_) {
      if (isGoal) setState(() {});
    },
    keyboardType: numeric
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    decoration: formDecoration(context, label),
  );
  Widget accounts(String label, {bool to = false}) {
    final d = widget.data!;
    return ChoiceField<String>(
      title: label,
      value: to ? destination : account,
      choices: {
        for (final a in d.accounts)
          if (!a.archived)
            a.id:
                '${a.name} · ${_money(context, withdrawal ? d.allocated(old!.id, a.id) : a.available)}',
      },
      icon: (id) => _icons[d.accounts.firstWhere((a) => a.id == id).icon]!,
      onChanged: (id) => setState(() {
        if (to) {
          destination = id;
        } else {
          account = id;
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final title = switch (widget.action) {
      _Action.account =>
        widget.editing == null ? 'Add account' : 'Edit account',
      _Action.transfer => 'Transfer money',
      _Action.goal => creating ? 'New savings' : 'Edit savings',
      _Action.deposit => entry == null ? 'Add money' : 'Edit contribution',
      _Action.withdraw => entry == null ? 'Withdraw' : 'Edit withdrawal',
    };
    String? schedule;
    if (isGoal && strategy != _Strategy.flexible) {
      try {
        final g = draft(), today = dayOnly(DateTime.now());
        final p = g.plan(
          today,
          old?.frequency == frequency ? widget.data!.periodNet[g.id] ?? 0 : 0,
        );
        if (p != null)
          schedule =
              '${_money(context, p.amount)} due ${_date.format(p.due)}${strategy == _Strategy.contribution && p.completion != null ? " · Estimated finish ${_date.format(p.completion!)}" : ""}';
      } on MoneyError {
        /* Incomplete form */
      }
    }
    final children = <Widget>[
      Text(title, style: AppType.pageTitle),
      if (isGoal || widget.action == _Action.account) ...[
        field(name, isGoal ? 'Savings name' : 'Account name', numeric: false),
        if (!isGoal &&
            widget.editing?.id != cashId &&
            widget.editing?.id != bankId)
          ChoiceField<AccountKind>(
            title: 'Account type',
            value: kind,
            choices: const {
              AccountKind.cash: 'Cash',
              AccountKind.bank: 'Bank',
              AccountKind.wallet: 'Digital wallet',
            },
            onChanged: (v) => setState(() {
              kind = v;
              icon = v.name;
            }),
          ),
        ChoiceField<String>(
          title: 'Icon',
          value: icon,
          choices: {
            for (final k in _icons.keys) k: k[0].toUpperCase() + k.substring(1),
          },
          icon: (k) => _icons[k]!,
          onChanged: (v) => setState(() => icon = v),
        ),
        if (!isGoal) field(amount, 'Opening balance (optional)'),
        if (isGoal) ...[
          field(target, 'Target (blank for general savings)'),
          if (creating) ...[
            field(amount, 'Already saved (optional)'),
            if (amount.text.trim().isNotEmpty) accounts('Reserve from'),
          ],
          ChoiceField<_Strategy>(
            title: 'Saving strategy',
            value: strategy,
            choices: const {
              _Strategy.flexible: 'Save anytime',
              _Strategy.deadline: 'Fixed deadline',
              _Strategy.contribution: 'Fixed contribution',
            },
            onChanged: (s) => setState(() => strategy = s),
          ),
          if (strategy != _Strategy.flexible)
            ChoiceField<Frequency>(
              title: 'Frequency',
              value: frequency,
              choices: {for (final f in Frequency.values) f: _name(f)},
              onChanged: (v) => setState(() => frequency = v),
            ),
          if (strategy == _Strategy.deadline)
            CustomButtonOne(
              type: ButtonType.secondary,
              icon: Icons.calendar_month_outlined,
              text: deadline == null
                  ? 'Choose target date'
                  : _date.format(deadline!),
              onTap: () async {
                final d = await pickSavingsDeadline(
                  context,
                  deadline ?? DateTime.now().add(const Duration(days: 90)),
                );
                if (mounted && d != null) setState(() => deadline = d);
              },
            ),
          if (strategy == _Strategy.contribution)
            field(fixed, 'Contribution per period'),
          if (schedule != null) Text(schedule, style: AppType.tileTitle),
        ],
      ] else ...[
        accounts(withdrawal ? 'Release from' : 'From account'),
        if (widget.action == _Action.transfer) accounts('To account', to: true),
        field(amount, 'Amount'),
        if (widget.action != _Action.transfer) ...[
          field(name, 'Note (optional)', numeric: false),
          Text(
            withdrawal
                ? 'Released money stays in the same account.'
                : 'Reserved money stays in this account and reduces available funds.',
            style: AppType.tileSubtitle,
          ),
        ],
      ],
      if (error != null)
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      CustomButtonOne(
        text: busy ? 'Saving…' : 'Save',
        onTap: busy ? null : () => save(),
      ),
      if (entry != null)
        CustomButtonOne(
          type: ButtonType.danger,
          text: 'Delete entry',
          onTap: busy
              ? null
              : () async {
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete savings entry?'),
                      content: const Text(
                        'This adjusts your saved amount and available funds.',
                      ),
                      actions: [
                        CustomButtonOne(
                          text: 'Cancel',
                          type: ButtonType.secondary,
                          onTap: () => Navigator.pop(ctx, false),
                        ),
                        CustomButtonOne(
                          text: 'Delete',
                          type: ButtonType.danger,
                          onTap: () => Navigator.pop(ctx, true),
                        ),
                      ],
                    ),
                  );
                  if (mounted && yes == true) await save(remove: true);
                },
        ),
    ];
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          18,
          0,
          18,
          MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final child in children)
              Padding(padding: const EdgeInsets.only(bottom: 12), child: child),
          ],
        ),
      ),
    );
  }
}
