part of 'loans_page.dart';

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label, style: AppType.tileSubtitle)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppType.tileTitle,
          ),
        ),
      ],
    ),
  );
}

class _LoanSummary extends StatelessWidget {
  const _LoanSummary(this.loan);
  final Loan loan;
  @override
  Widget build(BuildContext context) {
    final l = loan, c = Theme.of(context).colorScheme;
    String money(int n) => _money(context, n);
    return SettingsPanel(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.lent ? 'To receive' : 'To repay',
                style: AppType.tileSubtitle,
              ),
              Text(
                money(l.remaining),
                style: AppType.pageTitle.copyWith(
                  color: l.lent ? c.income : c.expense,
                ),
              ),
              const SizedBox(height: 10),
              _Progress(l),
              const SizedBox(height: 10),
              _Fact(
                l.lent ? 'Total lent' : 'Total borrowed',
                money(l.principal),
              ),
              _Fact('Repaid', money(l.paid)),
              if (l.rate != LoanRate.free) ...[
                _Fact(
                  l.rate.title,
                  l.rate == LoanRate.fixed ? money(l.fee) : '${l.fee / 100}%',
                ),
                _Fact('Interest paid', money(l.interestPaid)),
                if (!l.writtenOff)
                  _Fact('Interest outstanding', money(l.interest)),
              ],
              if (l.writtenOff)
                _Fact('Written off', money(l.outstanding + l.interest)),
              if (l.nextDue != null && l.nextDue != l.due)
                _Fact('Next instalment', _date(l.nextDue!)),
              if (l.due != null) _Fact('Due date', _date(l.due!)),
              _Fact('Status', l.status),
            ],
          ),
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.l);
  final Loan l;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return LinearProgressIndicator(
      value: (l.principal - l.outstanding) / l.principal,
      semanticsLabel: 'Principal repaid',
      minHeight: 6,
      borderRadius: BorderRadius.circular(8),
      color: l.lent ? c.income : c.expense,
      backgroundColor: c.onSurface.withValues(alpha: .09),
    );
  }
}

class _AgreementCard extends StatelessWidget {
  const _AgreementCard(this.l);
  final Loan l;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final next = l.nextDue;
    final percent = ((l.principal - l.outstanding) * 100 / l.principal).floor();
    final kind = l.bank
        ? 'Bank loan'
        : l.lent
        ? 'Lent'
        : 'Borrowed';
    final due = next == null
        ? 'Started ${_date(l.start)}'
        : 'Due ${_date(next)}';
    return InkWell(
      onTap: () => _sheet(context, _Agreement(l)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.row['title'] as String,
                    style: AppType.tileTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              '$kind  ·  ${l.status}  ·  $due',
              style: AppType.tileSubtitle.copyWith(
                color: l.overdue ? c.error : c.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            _Fact(
              l.lent ? 'To receive' : 'To repay',
              _money(context, l.remaining),
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: (l.principal - l.outstanding) / l.principal,
              semanticsLabel: 'Principal repaid',
              minHeight: 4,
              borderRadius: BorderRadius.circular(4),
              color: c.tertiary,
              backgroundColor: c.onSurface.withValues(alpha: .09),
            ),
            const SizedBox(height: 7),
            Text(
              '$percent% of ${_money(context, l.principal)} repaid  ·  ${l.rate.title}',
              style: AppType.tileSubtitle.copyWith(color: c.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _MovementCard extends StatelessWidget {
  const _MovementCard(
    this.loan,
    this.entry, {
    this.showPerson = false,
    this.onTap,
    this.remove,
  });
  final Loan loan;
  final RowData entry;
  final bool showPerson;
  final VoidCallback? onTap, remove;
  @override
  Widget build(BuildContext context) {
    final l = loan, r = entry, c = Theme.of(context).colorScheme;
    final incoming = r['type'] == 'income',
        ink = incoming ? c.income : c.expense;
    final label = r == l.row
        ? (l.lent ? 'Money lent' : 'Money borrowed')
        : l.advance(r)
        ? (l.lent ? 'Lent more' : 'Borrowed more')
        : (l.lent ? 'Repayment received' : 'Repayment sent');
    final time = loanDate(r['transaction_timestamp'] as int);
    final charge = l.charges[r['id']] ?? 0;
    return Material(
      color: c.surfaceContainer,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(context.panelRadius),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: ink.withValues(alpha: .12),
                    child: Icon(
                      incoming
                          ? Icons.south_west_rounded
                          : Icons.north_east_rounded,
                      color: ink,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          showPerson ? l.name : label,
                          style: AppType.tileTitle,
                        ),
                        Text(
                          showPerson ? label : r['title'] as String,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.tileSubtitle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${incoming ? "+" : "−"}${_money(context, loanCents(r))}',
                      textAlign: TextAlign.end,
                      style: AppType.tileTitle.copyWith(color: ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${DateFormat.yMMMd().add_jm().format(time)}  ·  ${accountNames[r["account_id"]] ?? "Unknown"}',
                style: AppType.tileSubtitle.copyWith(color: c.onSurfaceVariant),
              ),
              if (!showPerson) ...[
                if ((r['notes'] as String?)?.trim().isNotEmpty == true)
                  Text(
                    r['notes'] as String,
                    style: AppType.tileSubtitle,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (charge > 0) _Fact('Interest', _money(context, charge)),
                const Divider(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Balance after  ${_money(context, l.balances[r["id"]]!)}',
                        style: AppType.tileSubtitle,
                      ),
                    ),
                    if (remove != null)
                      IconButton(
                        tooltip: 'Delete entry',
                        onPressed: remove,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
