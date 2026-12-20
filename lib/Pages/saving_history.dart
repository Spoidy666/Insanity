part of 'savings_page.dart';

class _Detail extends StatelessWidget {
  final String id;
  final bool account;
  const _Detail(this.id, {this.account = false});
  @override
  Widget build(BuildContext context) => _screen(
    context,
    account ? 'Account activity' : 'Savings details',
    _Data((data) {
      final g = account
          ? null
          : data.goals.where((g) => g.id == id).firstOrNull;
      if (!account && g == null) return const SizedBox.shrink();
      final a = account ? data.accounts.firstWhere((a) => a.id == id) : null;
      final cubit = context.read<SavingsCubit>();
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            sliver: SliverList.list(
              children: [
                if (a != null) ...[
                  Text(a.name, style: AppType.pageTitle),
                  Text(_name(a.kind), style: AppType.tileSubtitle),
                  const SizedBox(height: 12),
                  SettingsPanel(
                    children: [
                      for (final v in [
                        ('Balance', a.balance),
                        ('Reserved', a.reserved),
                        ('Available', a.available),
                        ('Opening balance', a.opening),
                      ])
                        SettingsRow(title: v.$1, value: _money(context, v.$2)),
                    ],
                  ),

                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      if (!a.archived)
                        CustomButtonOne(
                          text: 'Edit account',
                          type: ButtonType.inline,
                          icon: Icons.edit_outlined,
                          onTap: () => _form(
                            context,
                            _Editor(_Action.account, editing: a),
                          ),
                        ),
                      if (a.id != cashId && a.id != bankId)
                        CustomButtonOne(
                          text: a.archived ? 'Restore' : 'Archive',
                          type: ButtonType.inline,
                          icon: Icons.archive_outlined,
                          onTap: () async {
                            try {
                              await cubit.store.archiveAccount(
                                a.id,
                                !a.archived,
                              );
                              await refreshAccounts();
                              cubit.refresh();
                            } catch (e) {
                              if (context.mounted)
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      e is MoneyError
                                          ? e.message
                                          : 'Could not update account.',
                                    ),
                                  ),
                                );
                            }
                          },
                        ),
                    ],
                  ),
                  if (a.reserved > 0) ...[
                    const SettingsHeading('Savings allocation'),
                    SettingsPanel(
                      children: [
                        for (final goal in data.goals)
                          if (data.allocated(goal.id, id) > 0)
                            SettingsRow(
                              title: goal.name,
                              icon: _icons[goal.icon],
                              value: _money(
                                context,
                                data.allocated(goal.id, id),
                              ),
                              onTap: () => _push(context, _Detail(goal.id)),
                            ),
                      ],
                    ),
                  ],
                ] else if (g != null) ...[
                  _GoalCard(g, data, detail: true),
                  if (g.status != GoalStatus.archived) ...[
                    Row(
                      children: [
                        if (g.status == GoalStatus.active)
                          Expanded(
                            child: CustomButtonOne(
                              text: 'Add money',
                              onTap: () => _form(
                                context,
                                _Editor(_Action.deposit, data: data, goal: g),
                              ),
                            ),
                          ),
                        if (g.status == GoalStatus.active)
                          const SizedBox(width: 10),
                        Expanded(
                          child: CustomButtonOne(
                            type: ButtonType.secondary,
                            text: 'Withdraw',
                            onTap: g.saved > 0
                                ? () => _form(
                                    context,
                                    _Editor(
                                      _Action.withdraw,
                                      data: data,
                                      goal: g,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      if (g.status != GoalStatus.archived)
                        CustomButtonOne(
                          text: 'Edit',
                          icon: Icons.edit_outlined,
                          type: ButtonType.inline,
                          onTap: () => _form(
                            context,
                            _Editor(_Action.goal, data: data, goal: g),
                          ),
                        ),
                      CustomButtonOne(
                        text: 'Delete',
                        icon: Icons.delete_outline,
                        type: ButtonType.inline,
                        foreground: Theme.of(context).colorScheme.error,
                        onTap: () async {
                          final yes = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text('Delete ${g.name}?'),
                              content: Text(
                                'This permanently deletes the goal and its history. ${_money(context, g.saved)} will become available in the original accounts. Account balances and transactions stay unchanged.',
                              ),
                              actions: [
                                CustomButtonOne(
                                  text: 'Cancel',
                                  type: ButtonType.secondary,
                                  onTap: () => Navigator.pop(ctx, false),
                                ),
                                CustomButtonOne(
                                  text: 'Delete goal',
                                  type: ButtonType.danger,
                                  onTap: () => Navigator.pop(ctx, true),
                                ),
                              ],
                            ),
                          );
                          if (yes != true || !context.mounted) return;
                          try {
                            await cubit.store.deleteGoal(id);
                            cubit.refresh();
                            if (context.mounted) {
                              final shell = SavingsNavigation.of(context);
                              if (shell == null) {
                                Navigator.pop(context);
                              } else {
                                shell.close();
                              }
                            }
                          } catch (_) {
                            if (context.mounted)
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Could not delete goal.'),
                                ),
                              );
                          }
                        },
                      ),
                      CustomButtonOne(
                        text: 'Manage',
                        icon: Icons.tune_rounded,
                        type: ButtonType.inline,
                        onTap: () async {
                          final next = await chooseOption<GoalStatus>(
                            context,
                            title: 'Manage savings',
                            selected: null,
                            choices: {
                              if (g.status != GoalStatus.active)
                                GoalStatus.active:
                                    g.status == GoalStatus.archived
                                    ? 'Restore'
                                    : 'Resume',
                              if (g.status == GoalStatus.active)
                                GoalStatus.paused: 'Pause',
                              if (g.status != GoalStatus.completed &&
                                  g.status != GoalStatus.archived)
                                GoalStatus.completed: 'Mark complete',
                              if (g.status != GoalStatus.archived)
                                GoalStatus.archived:
                                    'Archive and keep funds reserved',
                            },
                          );
                          if (next != null && context.mounted) {
                            try {
                              await cubit.store.status(id, next);
                              cubit.refresh();
                            } catch (_) {
                              if (context.mounted)
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Could not update savings.'),
                                  ),
                                );
                            }
                          }
                        },
                      ),
                    ],
                  ),
                  if (g.status == GoalStatus.archived)
                    const Text(
                      'Funds remain reserved. Restore this goal to make changes.',
                    ),
                  if (g.saved > 0) ...[
                    const SettingsHeading('Reserved by account'),
                    SettingsPanel(
                      children: [
                        for (final account in data.accounts)
                          if (data.allocated(id, account.id) > 0)
                            SettingsRow(
                              title: account.name,
                              icon: _icons[account.icon],
                              value: _money(
                                context,
                                data.allocated(id, account.id),
                              ),
                            ),
                      ],
                    ),
                  ],
                ],
                const SettingsHeading('History'),
              ],
            ),
          ),
          _Activity(key: ObjectKey(data), id: id, goal: g, data: data),
        ],
      );
    }),
  );
}

class _Activity extends StatefulWidget {
  final String id;
  final Goal? goal;
  final Overview data;
  const _Activity({
    super.key,
    required this.id,
    required this.goal,
    required this.data,
  });
  @override
  State<_Activity> createState() => _ActivityState();
}

class _ActivityState extends State<_Activity> {
  final rows = <RowData>[];
  bool busy = false, more = true, failed = false;
  List<int> trend = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final store = context.read<SavingsCubit>().store;
      final page = await store.history(
        widget.id,
        goal: widget.goal != null,
        after: rows.lastOrNull,
      );
      if (rows.isEmpty && widget.goal != null && page.isNotEmpty)
        trend = await store.trend(widget.id, widget.goal!.saved);
      if (!mounted) return;
      rows.addAll(page.take(25));
      more = page.length > 25;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.goal;
    final c = Theme.of(context).colorScheme;
    final radius = context.panelRadius;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 120),
      sliver: SliverList.builder(
        itemCount: rows.length + 2,
        itemBuilder: (_, i) {
          if (i == 0) {
            if (trend.isEmpty) return const SizedBox.shrink();
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.surfaceContainer,
                borderRadius: BorderRadius.circular(radius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Saved balance · ${trend.length - 1} active ${trend.length == 2 ? "day" : "days"}',
                    style: AppType.tileSubtitle,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 110,
                    child: LineChart(
                      LineChartData(
                        minY: 0,
                        gridData: const FlGridData(show: false),
                        titlesData: const FlTitlesData(show: false),
                        borderData: FlBorderData(show: false),
                        lineTouchData: LineTouchData(
                          touchTooltipData: LineTouchTooltipData(
                            fitInsideHorizontally: true,
                            fitInsideVertically: true,
                            getTooltipColor: (_) => c.inverseSurface,
                            getTooltipItems: (spots) => [
                              for (final spot in spots)
                                LineTooltipItem(
                                  _money(context, spot.y.round()),
                                  AppType.tileTitle.copyWith(
                                    color: c.onInverseSurface,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              for (final (index, v) in trend.indexed)
                                FlSpot(index.toDouble(), v.toDouble()),
                            ],
                            color: c.tertiary,
                            isStrokeCapRound: true,
                            barWidth: 3,
                            dotData: const FlDotData(show: false),
                            belowBarData: BarAreaData(
                              show: true,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  c.tertiary.withValues(alpha: .25),
                                  c.tertiary.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      duration: context.settings.enabled(Option.animateCharts)
                          ? Motion.chart(context)
                          : Duration.zero,
                    ),
                  ),
                ],
              ),
            );
          }
          if (i > rows.length) {
            if (busy)
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            if (failed || more)
              return CustomButtonOne(
                text: failed ? 'Retry' : 'Show more',
                type: ButtonType.inline,
                onTap: load,
              );
            return rows.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(18),
                    child: Center(child: Text('No activity yet')),
                  )
                : const SizedBox.shrink();
          }
          final r = rows[i - 1], amount = r['amount'] as int;
          final note = r['note'] as String;
          final title = g == null
              ? r['label'] as String
              : note.isNotEmpty
              ? note
              : amount > 0
              ? 'Contribution'
              : 'Withdrawal';
          final date = _date.format(
            DateTime.fromMillisecondsSinceEpoch(r['at'] as int),
          );
          final ink = amount > 0 ? c.income : c.expense;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: c.surfaceContainer,
              borderRadius: BorderRadius.circular(radius),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                title: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text('$date · ${g == null ? note : r["label"]}'),
                trailing: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .36,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${amount > 0 ? "+" : ""}${_money(context, amount)}',
                      style: AppType.tileTitle.copyWith(color: ink),
                    ),
                  ),
                ),
                onTap: g == null || g.status == GoalStatus.archived
                    ? null
                    : () => _form(
                        context,
                        _Editor(
                          amount > 0 ? _Action.deposit : _Action.withdraw,
                          goal: g,
                          data: widget.data,
                          entry: r,
                        ),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}
