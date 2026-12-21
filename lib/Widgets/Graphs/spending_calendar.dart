part of 'report_cards.dart';

class _SpendingCalendar extends StatefulWidget {
  const _SpendingCalendar({required this.data});
  final GraphReport data;
  @override
  State<_SpendingCalendar> createState() => _SpendingCalendarState();
}

class _SpendingCalendarState extends State<_SpendingCalendar> {
  DateTime? selectedMonth;
  @override
  Widget build(BuildContext context) {
    final report = widget.data;
    final filter = report.filter;
    final keys = report.expenses.keys.toList()..sort();
    if (keys.isEmpty) return const Text('No spending in this period.');
    final last = keys.last;
    final month =
        filter?.date ?? selectedMonth ?? DateTime(last ~/ 12, last % 12 + 1);
    final number = month.year * 12 + month.month - 1;
    final scope = scopeFor('expense', DateFilter(month, DateFilterMode.month));
    final c = Theme.of(context).colorScheme;
    final money = context.watch<CurrencyCubit>().state.moneyFormat();
    void change(int delta) => setState(
      () => selectedMonth = DateTime(month.year, month.month + delta),
    );
    return Column(
      children: [
        Row(
          children: [
            if (filter == null)
              IconButton(
                tooltip: 'Previous month',
                onPressed: number > keys.first ? () => change(-1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
            Expanded(
              child: Text(
                DateFormat.yMMMM().format(month),
                textAlign: TextAlign.center,
                style: AppType.tileTitle,
              ),
            ),
            if (filter == null)
              IconButton(
                tooltip: 'Next month',
                onPressed: number < last ? () => change(1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
          ],
        ),
        ChartData<Series>(
          key: ValueKey(scope),
          loadingHeight: 230,
          load: (bloc) => bloc.series(scope),
          builder: (context, values, _) {
            final peak = values.values.fold<double>(0, math.max);
            final pad = DateTime(month.year, month.month).weekday - 1;
            final count = DateTime(month.year, month.month + 1, 0).day;
            Widget day(int n) {
              if (n < 1 || n > count) return const SizedBox.shrink();
              final amount = values[n] ?? 0;
              final date = DateTime(month.year, month.month, n);
              final selected =
                  filter?.mode == DateFilterMode.day && month.day == n;
              final bg = amount == 0
                  ? c.surfaceContainer
                  : Color.alphaBlend(
                      c.tertiary.withValues(
                        alpha: .15 + .85 * math.sqrt(amount / peak),
                      ),
                      c.surfaceContainer,
                    );
              final label =
                  '${DateFormat.yMMMd().format(date)} · ${money.format(amount)}';
              return Padding(
                padding: const EdgeInsets.all(2),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Material(
                    color: bg,
                    shape: RoundedRectangleBorder(
                      side: selected
                          ? BorderSide(width: 2, color: c.onSurface)
                          : BorderSide.none,
                      borderRadius: BorderRadius.circular(
                        context.panelRadius.clamp(0, 9),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Tooltip(
                      message: label,
                      child: InkWell(
                        onTap: amount <= 0
                            ? null
                            : () => showChartTransactions(
                                context,
                                Type.expense,
                                DateFilter(date, DateFilterMode.day),
                                label,
                              ),
                        child: Center(
                          child: Text(
                            '$n',
                            style: AppType.tileSubtitle.copyWith(
                              color: monochromeOn(bg),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            return Column(
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final name in const [
                      'M',
                      'T',
                      'W',
                      'T',
                      'F',
                      'S',
                      'S',
                    ])
                      Expanded(
                        child: Center(
                          child: Text(name, style: AppType.tileSubtitle),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                for (int start = 1 - pad; start <= count; start += 7)
                  Row(
                    children: [
                      for (int i = 0; i < 7; i++)
                        Expanded(child: day(start + i)),
                    ],
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Less', style: AppType.tileSubtitle),
                    for (final alpha in [.15, .36, .58, .79, 1.0])
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: c.tertiary.withValues(alpha: alpha),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    Text(
                      'Peak  ${money.format(peak)}',
                      style: AppType.tileSubtitle,
                    ),
                  ],
                ),
                if (filter?.mode == DateFilterMode.day)
                  const Text(
                    'Full month shown with the selected day outlined.',
                    style: AppType.tileSubtitle,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
