part of 'loans_page.dart';

class _Content extends StatelessWidget {
  const _Content({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        spacing: 12,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

Future<void> _message(BuildContext c, String text) => showDialog<void>(
  context: c,
  builder: (ctx) => AlertDialog(
    content: Text(text),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
    ],
  ),
);
Future<bool> _confirm(BuildContext c, String title, String text) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ??
    false;

class _People extends StatefulWidget {
  const _People();
  @override
  State<_People> createState() => _PeopleState();
}

class _PeopleState extends State<_People> {
  late Future<List<RowData>> people = _store.people();
  Future<void> edit([RowData? p]) async {
    final id = await _sheet<String>(context, _PersonForm(person: p));
    if (mounted && id != null) {
      if (p == null) {
        Navigator.pop(context, id);
      } else {
        setState(() => people = _store.people());
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<RowData>>(
    future: people,
    builder: (_, s) => _Content(
      children: [
        const Text('People & banks', style: AppType.pageTitle),
        for (final p in s.data ?? <RowData>[])
          ListTile(
            leading: _avatar(p),
            title: Text(p['name'] as String),
            subtitle: Text(
              [
                if (p['bank'] == 1) 'Bank',
                p['phone'],
                p['upi'],
              ].whereType<String>().where((v) => v.isNotEmpty).join(' / '),
            ),
            onTap: () => Navigator.pop(context, p['id']),
            trailing: IconButton(
              onPressed: () => edit(p),
              icon: const Icon(Icons.edit_outlined),
            ),
          ),
        CustomButtonOne(
          onTap: () => edit(),
          icon: Icons.person_add_outlined,
          text: 'Add person',
        ),
      ],
    ),
  );
}

class _PersonForm extends StatefulWidget {
  const _PersonForm({this.person, this.bank = false});
  final bool bank;
  final RowData? person;
  @override
  State<_PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends State<_PersonForm> {
  bool get bank => widget.bank || widget.person?['bank'] == 1;
  late final fields = <String, String>{
    for (final k in ['name', 'phone', 'upi'])
      k: widget.person?[k] as String? ?? '',
  };
  late String? photo = widget.person?['photo'] as String?;
  bool busy = false;
  Future<void> submit() async {
    setState(() => busy = true);
    try {
      var path = photo;
      if (path != null && path != widget.person?['photo']) {
        final docs = await getApplicationDocumentsDirectory();
        path = (await File(path).copy(
          '${docs.path}/person-${DateTime.now().microsecondsSinceEpoch}.jpg',
        )).path;
      }
      final id = await _store.savePerson(widget.person?['id'] as String?, {
        ...fields,
        'bank': bank ? 1 : 0,
        'photo': path,
      });
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted)
        await _message(
          context,
          e is MoneyError ? e.message : 'Unable to save this person.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _Content(
    children: [
      Text(
        bank
            ? (widget.person == null ? 'Add bank' : 'Edit bank')
            : widget.person == null
            ? 'Add person'
            : 'Edit person',
        style: AppType.pageTitle,
      ),
      if (photo != null && File(photo!).existsSync())
        Center(
          child: CircleAvatar(
            radius: 34,
            backgroundImage: FileImage(File(photo!)),
          ),
        ),
      TextButton(
        onPressed: () async {
          final image = await ImagePicker().pickImage(
            source: ImageSource.gallery,
            maxWidth: 480,
            maxHeight: 480,
          );
          if (mounted && image != null) setState(() => photo = image.path);
        },
        child: const Text('Choose profile photo'),
      ),
      if (photo != null)
        TextButton(
          onPressed: () => setState(() => photo = null),
          child: const Text('Remove photo'),
        ),
      for (final e in {
        'name': bank ? 'Bank name' : 'Name',
        'phone': 'Phone (optional)',
        'upi': 'UPI ID (optional)',
      }.entries)
        TextFormField(
          initialValue: fields[e.key],
          decoration: InputDecoration(labelText: e.value),
          onChanged: (v) => fields[e.key] = v.trim(),
          keyboardType: e.key == 'phone'
              ? TextInputType.phone
              : TextInputType.text,
        ),
      const Text(
        'Matching UPI messages for an open loan will need your review.',
        style: AppType.tileSubtitle,
      ),
      CustomButtonOne(
        onTap: busy ? null : submit,
        text: bank ? 'Save bank' : 'Save person',
      ),
    ],
  );
}

Future<bool> linkDebt(
  BuildContext context, {
  RowData? source,
  RowData? sms,
}) async {
  final data = (source ?? sms)!;
  final incoming = data['type'] == 'income';
  late final List<Loan> loans;
  try {
    loans = await _store.all();
  } catch (_) {
    if (context.mounted)
      await _message(context, 'Could not load agreements. Please try again.');
    return false;
  }
  if (!context.mounted) return false;
  for (final l in loans) {
    for (final entry in [l.row, ...l.movements]) {
      if (source != null && entry['id'] == source['id']) {
        if (l.archived || l.writtenOff) {
          await _message(
            context,
            'Restore or reopen the agreement in Debts & Loans before editing.',
          );
          return false;
        }
        return await _sheet<bool>(
              context,
              _LoanForm(loan: l, source: entry, editing: true, lent: l.lent),
            ) ??
            false;
      }
    }
  }
  final options = loans.where((l) => l.remaining > 0).toList();
  final match = (data['merchant'] ?? data['title']).toString().toUpperCase();
  options.sort(
    (a, b) => (a.row['upi'] == match ? 0 : 1).compareTo(
      b.row['upi'] == match ? 0 : 1,
    ),
  );
  final choice = await chooseOption<String>(
    context,
    title: 'Debts & Loans',
    selected: null,
    choices: {
      'new': incoming ? 'Money borrowed' : 'Money lent',
      for (final l in options)
        l.id:
            '${l.row["upi"] == match ? "UPI match - " : ""}${l.name} / ${l.lent == incoming
                ? "Repayment"
                : l.lent
                ? "Lend more"
                : "Borrow more"} / ${l.row["title"]} / ${_money(context, l.remaining)} remaining',
    },
  );
  if (!context.mounted || choice == null) return false;
  final parent = options.where((l) => l.id == choice).firstOrNull;
  return await _sheet<bool>(
        context,
        _LoanForm(
          source: source,
          sms: sms,
          loan: parent,
          advance: parent != null && parent.lent != incoming,
          lent: parent?.lent ?? !incoming,
        ),
      ) ??
      false;
}

class _LoanForm extends StatefulWidget {
  const _LoanForm({
    this.person,
    this.lent = true,
    this.bank = false,
    this.loan,
    this.source,
    this.editing = false,
    this.advance = false,
    this.sms,
  });
  final String? person;
  final bool lent, editing, advance, bank;
  final Loan? loan;
  final RowData? source, sms;
  @override
  State<_LoanForm> createState() => _LoanFormState();
}

class _LoanFormState extends State<_LoanForm> {
  Loan? get loan => widget.loan;
  RowData? get src => widget.source;
  RowData? get sms => widget.sms;
  bool get linkedEntry =>
      loan != null && (!widget.editing || src?['id'] != loan!.id);
  bool get advance =>
      linkedEntry && (widget.editing ? loan!.advance(src!) : widget.advance);
  bool get repayment => linkedEntry && !advance;
  bool get locked => src != null && !widget.editing;
  bool busy = false;
  late bool lent = widget.lent;
  late bool bank = loan?.bank ?? widget.bank;
  late String? person = loan?.person ?? widget.person;
  late String title = (src?['title'] ?? sms?['title'] ?? '') as String,
      notes = (src?['notes'] ?? sms?['notes'] ?? '') as String;
  late String amount = src != null
      ? (loanCents(src!) / 100).toStringAsFixed(2)
      : sms != null
      ? ((sms!['cents'] as int) / 100).toStringAsFixed(2)
      : '';
  late DateTime at = loanDate(
    (src?['transaction_timestamp'] ??
            sms?['at'] ??
            DateTime.now().millisecondsSinceEpoch)
        as int,
  );
  late Method method =
      Method.values
          .where((v) => v.name == (src?['method'] ?? sms?['method']))
          .firstOrNull ??
      payments.method;
  late String? account =
      src?['account_id'] as String? ??
      (sms == null
          ? payments.selected(method, activeAccounts)
          : activeAccounts.containsKey(sms?['account'])
          ? (sms?['account'] as String?)
          : null);
  late LoanRate rate = loan?.rate ?? LoanRate.free;
  late String fee = loan == null || loan!.fee == 0
      ? ''
      : (loan!.fee / 100).toStringAsFixed(2);
  late DateTime? due = loan?.due;
  late String cadence = loan?.row['cadence'] as String? ?? 'once';
  late bool remind = loan?.row['remind'] == 1;
  late Future<List<RowData>> people = _store.people();
  Future<void> submit() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final cents = parseMoney(amount);
      final cost = linkedEntry || rate == LoanRate.free ? 0 : parseMoney(fee);
      requireMoney(person != null, 'Choose a person.');
      requireMoney(cents != null && cents > 0, 'Enter a positive amount.');
      requireMoney(
        cost != null && cost >= 0,
        'Enter the interest amount or rate.',
      );
      final incoming = repayment ? lent : !lent;
      final name = (await people).firstWhere((p) => p['id'] == person)['name'];
      final label = advance
          ? (lent ? "Additional loan to" : "Borrowed more from")
          : repayment
          ? 'Repayment'
          : lent
          ? 'Lent to'
          : 'Borrowed from';
      if (!mounted) return;
      final ok = await saveWithSavings(
        context,
        (release) => _store.save(
          transaction: {
            'title': title.trim().isEmpty ? '$label $name' : title.trim(),
            'notes': notes.trim(),
            'amount': cents! / 100,
            'type': incoming ? 'income' : 'expense',
            'method': method.name,
            'account_id': account,
            'transaction_timestamp': at.millisecondsSinceEpoch,
          },
          terms: {
            'person': person,
            'rate': rate.name,
            'fee': cost,
            'due': due?.millisecondsSinceEpoch,
            'cadence': cadence,
            'remind': remind && (due != null || cadence != 'once') ? 1 : 0,
          },
          advance: advance,
          parent: linkedEntry ? loan!.id : null,
          existing: src?['id'] as String?,
          editing: widget.editing,
          sms: sms?['id'] as String?,
          release: release,
        ),
      );
      if (mounted && ok) {
        _changed(context);
        if (sms != null) smsRevision.value++;
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted)
        await _message(
          context,
          e is MoneyError
              ? e.message
              : 'Could not save this entry. Check the account and loan details.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _Content(
    children: [
      Text(
        advance
            ? (lent ? 'Lend more' : 'Borrow more')
            : repayment
            ? (lent ? 'Repayment received' : 'Repayment sent')
            : widget.editing
            ? 'Edit agreement'
            : 'New loan',
        style: AppType.pageTitle,
      ),
      if (locked)
        const Text(
          'This links the existing transaction without moving cash again.',
        ),
      if (!linkedEntry && src == null && sms == null)
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('I lent')),
            ButtonSegment(value: false, label: Text('I borrowed')),
          ],
          selected: {lent},
          onSelectionChanged: (v) => setState(() {
            lent = v.single;
            if (lent && bank) {
              bank = false;
              person = null;
            }
          }),
        ),
      if (linkedEntry)
        SettingsPanel(
          children: [
            ListTile(
              leading: _avatar(loan!.row),
              title: Text(loan!.name),
              subtitle: Text(
                '${loan!.row["title"]}\n${_money(context, loan!.remaining)} outstanding',
              ),
            ),
            if (advance)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(
                  'Uses the existing terms and due date. Percentage interest on the extra amount starts on the selected date.',
                  style: AppType.tileSubtitle,
                ),
              ),
          ],
        )
      else ...[
        if (src != null || sms != null) Text(lent ? 'I lent' : 'I borrowed'),
        if (!lent)
          ChoiceField<bool>(
            title: 'Borrowed from',
            value: bank,
            choices: const {false: 'Person', true: 'Bank'},
            onChanged: (v) => setState(() {
              if (bank != v) {
                bank = v;
                person = null;
              }
            }),
          ),
        FutureBuilder<List<RowData>>(
          future: people,
          builder: (_, s) => ChoiceField<String>(
            title: bank ? 'Bank' : 'Person',
            value: person,
            choices: {
              for (final p in s.data ?? <RowData>[])
                if ((p['bank'] == 1) == bank)
                  p['id'] as String: '${p["name"]} ${p["upi"] ?? ""}',
            },
            onChanged: (v) => setState(() => person = v),
          ),
        ),
        TextButton(
          onPressed: () async {
            final id = await _sheet<String>(context, _PersonForm(bank: bank));
            if (mounted && id != null)
              setState(() {
                person = id;
                people = _store.people();
              });
          },
          child: Text(bank ? 'Add bank' : 'Add person'),
        ),
      ],
      TextFormField(
        initialValue: title,
        onChanged: (v) => title = v,
        decoration: const InputDecoration(labelText: 'Title (optional)'),
      ),
      TextFormField(
        readOnly: locked,
        initialValue: amount,
        onChanged: (v) => amount = v,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'Amount'),
      ),
      if (!locked) ...[
        PaymentFields(
          method: method,
          account: account,
          onChanged: (m, a) => setState(() {
            method = m;
            account = a;
          }),
        ),
        TransactionDateField(
          selectedDate: at,
          onChanged: (v) => setState(() => at = v),
        ),
      ] else
        Text('${accountNames[account]} / ${_date(at)}'),
      if (!linkedEntry) ...[
        ChoiceField<LoanRate>(
          title: 'Interest',
          value: rate,
          choices: {for (final r in LoanRate.values) r: r.title},
          onChanged: (r) => setState(() {
            rate = r;
            fee = '';
          }),
        ),
        if (rate != LoanRate.free) ...[
          TextFormField(
            key: ValueKey(rate),
            initialValue: fee,
            decoration: InputDecoration(
              labelText: rate == LoanRate.fixed ? 'Fixed interest' : 'Rate (%)',
            ),
            onChanged: (v) => fee = v,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          Text(
            rate == LoanRate.fixed
                ? 'Interest is due upfront and paid first.'
                : 'Daily simple interest on ${rate == LoanRate.reducing ? "remaining" : "original"} principal, using ${rate == LoanRate.monthly ? 30 : 365} days. Payments cover interest first.',
            style: AppType.tileSubtitle,
          ),
        ],
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(due == null ? 'Add due date' : 'Due ${_date(due!)}'),
          trailing: due == null
              ? const Icon(Icons.event_outlined)
              : IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => due = null),
                ),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: due != null && due!.isAfter(at) ? due! : at,
              firstDate: at,
              lastDate: DateTime(2200),
            );
            if (mounted && d != null) setState(() => due = d);
          },
        ),
        ChoiceField<String>(
          title: 'Repayment schedule',
          value: cadence,
          choices: const {
            'once': 'No instalments',
            'weekly': 'Weekly',
            'monthly': 'Monthly',
          },
          onChanged: (v) => setState(() => cadence = v),
        ),
        if (cadence != 'once')
          const Text(
            'Each repayment advances the schedule by one interval from the loan date. The final due date takes priority.',
            style: AppType.tileSubtitle,
          ),
        if (due != null || cadence != 'once')
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Due reminders'),
            subtitle: const Text('Requires app notifications'),
            value: remind,
            onChanged: (v) => setState(() => remind = v),
          ),
      ],
      TextFormField(
        initialValue: notes,
        onChanged: (v) => notes = v,
        decoration: const InputDecoration(labelText: 'Notes'),
      ),
      CustomButtonOne(
        onTap: busy ? null : submit,
        text: locked
            ? 'Link transaction'
            : repayment
            ? 'Save repayment'
            : advance
            ? 'Save additional amount'
            : 'Save agreement',
      ),
    ],
  );
}
