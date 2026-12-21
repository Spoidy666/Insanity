part of 'sms_entry_page.dart';

class _SmsForm extends StatelessWidget {
  const _SmsForm(this.title, this.children);
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(title, style: AppType.pageTitle),
          ...children,
        ],
      ),
    ),
  );
}

class SmsLinkSheet extends StatefulWidget {
  const SmsLinkSheet({super.key, this.row});
  final RowData? row;
  @override
  State<SmsLinkSheet> createState() => _LinkState();
}

class _LinkState extends State<SmsLinkSheet> {
  late final sender = TextEditingController(
    text: widget.row?['sender'] as String?,
  );
  late final suffix = TextEditingController(
    text: widget.row?['suffix'] as String?,
  );
  String? account, error;
  bool saving = false;
  @override
  void dispose() {
    sender.dispose();
    suffix.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving || account == null) return;
    setState(() => saving = true);
    try {
      await _store.link(sender.text, suffix.text.trim(), account!);
      if (mounted) Navigator.pop(context, account);
    } catch (e) {
      if (mounted)
        setState(() {
          error = e is MoneyError ? e.message : 'Could not link account.';
          saving = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => _SmsForm('Link bank account', [
    const Text(
      'Check the sender against a genuine bank message. Use only the last four digits. Multiple matches require review.',
      style: AppType.tileSubtitle,
    ),
    CustomTextField(
      controller: sender,
      label: 'Exact SMS sender',
      keyType: TextInputType.text,
    ),
    CustomTextField(
      controller: suffix,
      label: 'Last four digits',
      keyType: TextInputType.number,
    ),
    ChoiceField<String>(
      title: 'Account',
      value: account,
      choices: activeAccounts,
      onChanged: (v) => setState(() => account = v),
    ),
    if (error != null)
      Text(
        error!,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    CustomButtonOne(
      text: 'Link account',
      onTap: saving || account == null ? null : save,
    ),
  ]);
}

class SmsEditor extends StatefulWidget {
  const SmsEditor({
    super.key,
    required this.row,
    required this.mapping,
    required this.categories,
    this.matches = const [],
  });
  final List<RowData> matches;
  final RowData row;
  final bool mapping;
  final Map<String, String> categories;
  @override
  State<SmsEditor> createState() => _EditorState();
}

class _EditorState extends State<SmsEditor> {
  RowData get row => widget.row;
  late final title = TextEditingController(text: row['title'] as String?);
  late final notes = TextEditingController(
    text: (widget.mapping ? row['aliases'] : row['notes']) as String?,
  );
  late final amount = TextEditingController(
    text:
        row['cents'] == null ||
            row['currency'] != context.read<CurrencyCubit>().state.code
        ? ''
        : ((row['cents'] as int) / 100).toStringAsFixed(2),
  );
  late String? account = activeAccounts.containsKey(row['account'])
      ? row['account'] as String?
      : null;
  late String? category = row['category'] as String?;
  late String? method = row['method'] == '' ? null : row['method'] as String?;
  late String type = row['type'] as String;
  late DateTime date = DateTime.fromMillisecondsSinceEpoch(row['at'] as int);
  late bool review = row['review'] == 1;
  bool saving = false;
  String? error;
  @override
  void dispose() {
    title.dispose();
    notes.dispose();
    amount.dispose();
    super.dispose();
  }

  Future<void> save({bool reject = false, RowData? match}) async {
    if (saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (match != null) {
        final ledger = context.read<TransactionBloc>();
        if (!await saveWithSavings(
          context,
          (release) => _store.reconcile(row, match, release),
        ))
          return;
        if (!ledger.isClosed) ledger.add(const LoadTransactions());
        scheduleRevision.value++;
      } else if (widget.mapping) {
        await _store.mapMerchant(
          row['merchant'] as String,
          title.text,
          category,
          review,
          notes.text,
        );
      } else if (reject) {
        await _store.reject(row['id'] as String);
      } else {
        final cents = parseMoney(amount.text);
        if (title.text.trim().isEmpty ||
            cents == null ||
            cents <= 0 ||
            method == null ||
            !activeAccounts.containsKey(account) ||
            !widget.categories.containsKey(category)) {
          throw const MoneyError(
            'Check the title, amount, method, account and category.',
          );
        }
        final values = <String, Object?>{
          'title': title.text.trim(),
          'notes': notes.text.trim(),
          'amount': cents / 100,
          'category_id': category,
          'type': type,
          'method': method,
          'account_id': account,
          'transaction_timestamp': date.millisecondsSinceEpoch,
        };
        final ledger = context.read<TransactionBloc>();
        final ok = await saveWithSavings(
          context,
          (release) => _store.approve(row['id'] as String, values, release),
        );
        if (!ok) return;
        if (!ledger.isClosed) ledger.add(const LoadTransactions());
      }
      if (!widget.mapping) smsRevision.value++;
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        setState(
          () => error = e is MoneyError
              ? e.message
              : 'Could not save. Check your selection.',
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mapping = widget.mapping;
    final currency = context.watch<CurrencyCubit>().state.code;
    return _SmsForm(mapping ? 'Merchant mapping' : 'Review transaction', [
      if (mapping) ...[
        Text(row['merchant'] as String, style: AppType.tileTitle),
        const Text(
          'Applies to future detections only. Leave the title blank to use the suggested name.',
          style: AppType.tileSubtitle,
        ),
      ] else ...[
        Text(
          "${_senderLabel(row)} · ${row['currency']} ${((row['cents'] as int) / 100).toStringAsFixed(2)}",
          style: AppType.tileTitle,
        ),
        if (row['reference'] != '')
          Text("Reference ${row['reference']}", style: AppType.tileSubtitle),
        if (row['reason'] != '')
          Text(
            "${row['reason']}. Check your ledger before adding a new transaction. Reject if already recorded or an internal transfer.",
            style: AppType.tileSubtitle,
          ),
        if (row['currency'] != currency)
          Text(
            'Different currency. Enter the equivalent amount in $currency before approving.',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
      if (!mapping && row['currency'] == currency)
        OutlinedButton(
          onPressed: saving
              ? null
              : () async {
                  if (await linkDebt(context, sms: row) && context.mounted)
                    Navigator.pop(context, true);
                },
          child: const Text('Record as loan or repayment'),
        ),
      if (widget.matches.isNotEmpty) ...[
        const Text('Possible matches', style: AppType.tileTitle),
        for (final m in widget.matches)
          ListTile(
            title: Text(matchLabel(m)),
            trailing: const Icon(Icons.link),
            onTap: saving
                ? null
                : () async {
                    final yes = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: Text(matchLabel(m)),
                        content: Text(switch (m['kind']) {
                          'transfer' =>
                            'Record one transfer and close both detections? Check that the transfer has not already been recorded.',
                          'recurring' =>
                            'Record this scheduled occurrence once using its saved details?',
                          _ =>
                            'Link to the existing transaction without recording a new payment?',
                        }),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('Confirm'),
                          ),
                        ],
                      ),
                    );
                    if (mounted && yes == true) await save(match: m);
                  },
          ),
        const Text(
          'Or record a separate transaction',
          style: AppType.tileTitle,
        ),
      ],
      CustomTextField(
        controller: title,
        label: mapping ? 'Automatic title' : 'Title',
        keyType: TextInputType.text,
      ),
      if (!mapping) ...[
        CustomTextField(
          controller: amount,
          label: 'Amount ($currency)',
          keyType: const TextInputType.numberWithOptions(decimal: true),
        ),
        ChoiceField<String>(
          title: 'Type',
          value: type,
          choices: const {'expense': 'Expense', 'income': 'Income'},
          onChanged: (v) => setState(() => type = v),
        ),
        ChoiceField<String>(
          title: 'Payment method',
          value: method,
          choices: const {'upi': 'UPI', 'card': 'Card', 'cash': 'Cash'},
          onChanged: (v) => setState(() => method = v),
        ),
        ChoiceField<String>(
          title: 'Account',
          value: account,
          choices: activeAccounts,
          onChanged: (v) => setState(() => account = v),
        ),
        if (row['suffix'] != '')
          TextButton(
            onPressed: () async {
              final id = await showModalBottomSheet<String>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => SmsLinkSheet(row: row),
              );
              if (mounted && id != null) setState(() => account = id);
            },
            child: const Text('Link sender for future payments'),
          ),
        TransactionDateField(
          selectedDate: date,
          onChanged: (v) => setState(() => date = v),
        ),
      ],
      ChoiceField<String>(
        title: 'Category',
        value: category ?? (mapping ? '' : null),
        choices: {if (mapping) '': 'Suggested category', ...widget.categories},
        onChanged: (v) => setState(() => category = v.isEmpty ? null : v),
      ),
      CustomTextField(
        controller: notes,
        label: mapping ? 'Exact aliases, comma separated' : 'Notes',
        keyType: TextInputType.multiline,
      ),
      if (mapping)
        CustomToggle(
          title: const Text('Always review this merchant'),
          value: review,
          onChanged: (v) => setState(() => review = v),
        ),
      if (error != null)
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      CustomButtonOne(
        text: mapping ? 'Save mapping' : 'Approve and record',
        onTap: saving ? null : () => save(),
      ),
      if (mapping)
        TextButton(
          onPressed: () => setState(() {
            title.clear();
            notes.clear();
            category = null;
            review = false;
          }),
          child: const Text('Reset to suggestions'),
        )
      else
        CustomButtonOne(
          text: 'Reject',
          type: ButtonType.inline,
          onTap: saving ? null : () => save(reject: true),
        ),
    ]);
  }

  String matchLabel(RowData m) {
    if (m['kind'] == 'transfer') {
      final a = accountNames[row['account']], b = accountNames[m['account']];
      return row['type'] == 'expense'
          ? 'Transfer from $a to $b'
          : 'Transfer from $b to $a';
    }
    if (m['kind'] == 'recurring')
      return "Recurring · ${m['title']} · ${m['due']}";
    return "Recorded · ${m['title']} · ${DateFormat.yMMMd().format(DateTime.fromMillisecondsSinceEpoch(m['transaction_timestamp'] as int))}";
  }
}
