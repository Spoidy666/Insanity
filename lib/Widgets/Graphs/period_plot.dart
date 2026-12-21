part of 'report_cards.dart';

class _CategoryPlot extends StatefulWidget {
  const _CategoryPlot({required this.data, required this.names});
  final GraphReport data;
  final Map<String, String> names;
  @override
  State<_CategoryPlot> createState() => _CategoryPlotState();
}

class _CategoryPlotState extends State<_CategoryPlot> {
  String? selected;
  @override
  Widget build(BuildContext context) {
    final series = widget.data.categories;
    if (series.isEmpty) return const Text('No expenses for this period.');
    final ids = series.keys.toList()
      ..sort(
        (a, b) =>
            GraphReport.sum(series[b]!).compareTo(GraphReport.sum(series[a]!)),
      );
    final id = ids.contains(selected) ? selected! : ids.first;
    final choices = {
      for (final key in ids) key: widget.names[key] ?? 'Unknown',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: () async {
            final next = await chooseOption<String>(
              context,
              title: 'Expense category',
              choices: choices,
              selected: id,
            );
            if (mounted && next != null) setState(() => selected = next);
          },
          child: Row(
            children: [
              Expanded(child: Text(choices[id]!)),
              const Icon(Icons.expand_more_rounded),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _PeriodPlot(
          key: ValueKey(id),
          data: widget.data,
          kind: GraphKind.categories,
          category: id,
        ),
      ],
    );
  }
}

class _PeriodPlot extends StatefulWidget {
  const _PeriodPlot({
    super.key,
    required this.data,
    required this.kind,
    this.category,
  });
  final GraphReport data;
  final GraphKind kind;
  final String? category;
  @override
  State<_PeriodPlot> createState() => _PeriodPlotState();
}

class _PeriodPlotState extends State<_PeriodPlot> {
  int offset = 0;
  int? picked;
  String tick(int key, {bool short = false}) {
    final date = widget.data.filter?.date;
    if (date == null)
      return DateFormat(
        short ? 'MMM yy' : 'MMMM yyyy',
      ).format(DateTime(key ~/ 12, key % 12 + 1));
    if (widget.data.filter!.mode == DateFilterMode.day)
      return '${key.toString().padLeft(2, '0')}:00';
    return DateFormat('d MMM').format(DateTime(date.year, date.month, key));
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data, kind = widget.kind;
    final c = Theme.of(context).colorScheme;
    final format = context.watch<CurrencyCubit>().state.moneyFormat();
    final paired = kind == GraphKind.comparison;
    final bars = paired || kind == GraphKind.flow;
    final saving = kind == GraphKind.growth;
    final keys = d.buckets(saving: saving);
    if (keys.isEmpty) return const Text('No activity for this period.');
    final values = switch (kind) {
      GraphKind.categories => d.categories[widget.category]!,
      GraphKind.flow => d.flow,
      GraphKind.debt => d.outstanding,
      GraphKind.worth => d.worth,
      GraphKind.comparison => d.income,
      _ => d.cumulative(saving: saving),
    };
    final end = keys.length - math.min<int>(offset, keys.length - 1);
    final visible = keys.sublist(math.max(0, end - 12), end);
    double a(int i) => values[visible[i]] ?? 0;
    double b(int i) => d.expenses[visible[i]] ?? 0;
    final index = picked == null ? -1 : visible.indexOf(picked!);
    final firstKey = keys.first;
    final lastKey = keys.last;
    final rangeTitle = d.filter == null
        ? (firstKey == lastKey
              ? 'All time'
              : 'All time · ${tick(firstKey, short: true)} – ${tick(lastKey, short: true)}')
        : (d.filter!.mode == DateFilterMode.day
                  ? DateFormat.yMMMd()
                  : DateFormat.yMMMM())
              .format(d.filter!.date);
    final headline = index >= 0
        ? a(index)
        : (saving ||
                  kind == GraphKind.balance ||
                  kind == GraphKind.debt ||
                  kind == GraphKind.worth
              ? values[lastKey] ?? 0.0
              : GraphReport.sum(values));
    final range = [
      for (int i = 0; i < visible.length; i++) ...[a(i), if (paired) b(i)],
    ];
    final lo = math.min(0.0, range.reduce(math.min));
    final hi = math.max(0.0, range.reduce(math.max));
    final interval = (hi - lo) == 0 ? 1.0 : (hi - lo) / 3;
    final compact = NumberFormat.compact();
    final grid = FlGridData(
      drawVerticalLine: false,
      horizontalInterval: interval,
      getDrawingHorizontalLine: (v) => FlLine(
        color: c.onSurface.withValues(alpha: v == 0 ? .23 : .08),
        strokeWidth: 1,
      ),
    );
    const none = AxisTitles();
    final titles = FlTitlesData(
      topTitles: none,
      rightTitles: none,
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 44,
          interval: interval,
          minIncluded: false,
          maxIncluded: false,
          getTitlesWidget: (v, m) => Text(
            compact.format(v),
            style: AppType.tileSubtitle.copyWith(fontSize: 11),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 26,
          interval: 1,
          getTitlesWidget: (v, m) {
            final i = v.round();
            if (i < 0 ||
                i >= visible.length ||
                i != v ||
                !(i == 0 ||
                    i == visible.length - 1 ||
                    (visible.length >= 5 && i == visible.length ~/ 2)))
              return const SizedBox.shrink();
            return SideTitleWidget(
              meta: m,
              child: Text(
                tick(visible[i], short: true),
                style: AppType.tileSubtitle.copyWith(fontSize: 11),
              ),
            );
          },
        ),
      ),
    );
    final duration =
        context.watchSection(Section.charts).enabled(Option.animateCharts)
        ? Motion.chart(context)
        : Duration.zero;
    void select(int? i) {
      setState(
        () => picked =
            i == null || i < 0 || i >= visible.length || picked == visible[i]
            ? null
            : visible[i],
      );
    }

    void page(int step) => setState(() {
      offset = math.max(0, offset + step);
      picked = null;
    });
    final minY = lo - interval * .15, maxY = hi + interval * .25;
    final tone = kind == GraphKind.flow
        ? (headline < 0 ? c.expense : c.income)
        : c.tertiary;
    Widget amount(String label, double value, Color colour) => Text(
      '$label  ${format.format(value)}',
      style: AppType.tileTitle.copyWith(color: colour),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (keys.length > 12)
              IconButton(
                tooltip: 'Earlier periods',
                onPressed: end > 12 ? () => page(12) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
            Expanded(
              child: Text(
                index < 0 ? rangeTitle : tick(visible[index]),
                textAlign: TextAlign.center,
                style: AppType.tileTitle,
              ),
            ),
            if (keys.length > 12)
              IconButton(
                tooltip: 'Later periods',
                onPressed: offset > 0 ? () => page(-12) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
          ],
        ),
        if (index >= 0)
          TextButton(
            onPressed: () => setState(() => picked = null),
            child: const Text('Show period total'),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          children: [
            amount(
              paired
                  ? 'Income'
                  : kind == GraphKind.flow
                  ? 'Net'
                  : kind == GraphKind.categories
                  ? 'Spent'
                  : saving
                  ? 'Saved'
                  : 'Balance',
              headline,
              paired ? c.income : tone,
            ),
            if (paired)
              amount(
                'Expenses',
                index < 0 ? GraphReport.sum(d.expenses) : b(index),
                c.expense,
              ),
          ],
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(right: 17),
          child: SizedBox(
            height: 182,
            child: bars
                ? BarChart(
                    BarChartData(
                      minY: minY,
                      maxY: maxY,
                      gridData: grid,
                      titlesData: titles,
                      borderData: FlBorderData(show: false),
                      barTouchData: BarTouchData(
                        handleBuiltInTouches: false,
                        touchCallback: (e, r) {
                          if (e is FlTapUpEvent)
                            select(r?.spot?.touchedBarGroupIndex);
                        },
                      ),
                      barGroups: [
                        for (int i = 0; i < visible.length; i++)
                          BarChartGroupData(
                            x: i,
                            barsSpace: 2,
                            barRods: [
                              for (final v in [a(i), if (paired) b(i)].indexed)
                                BarChartRodData(
                                  toY: v.$2,
                                  width: paired ? 6 : 10,
                                  borderRadius: BorderRadius.circular(3),
                                  color:
                                      (v.$1 == 1 || v.$2 < 0
                                              ? c.expense
                                              : c.income)
                                          .withValues(
                                            alpha: i == index ? 1 : .64,
                                          ),
                                ),
                            ],
                          ),
                      ],
                    ),
                    duration: duration,
                  )
                : LineChart(
                    LineChartData(
                      minX: visible.length == 1 ? -1 : 0,
                      maxX: math.max(1, visible.length - 1).toDouble(),
                      minY: minY,
                      maxY: maxY,
                      titlesData: titles,
                      gridData: grid,
                      borderData: FlBorderData(show: false),
                      lineTouchData: LineTouchData(
                        handleBuiltInTouches: false,
                        touchCallback: (e, r) {
                          if (e is FlTapUpEvent)
                            select(r?.lineBarSpots?.firstOrNull?.spotIndex);
                        },
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: [
                            for (int i = 0; i < visible.length; i++)
                              FlSpot(i.toDouble(), a(i)),
                          ],
                          color: tone,
                          barWidth: 3,
                          isStrokeCapRound: true,
                          dotData: FlDotData(
                            checkToShowDot: (spot, _) => spot.x == index,
                          ),
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                tone.withValues(alpha: .19),
                                tone.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    duration: duration,
                  ),
          ),
        ),
        const SizedBox(height: 6),
        TextButton.icon(
          icon: const Icon(Icons.view_list_outlined, size: 18),
          label: Text('${d.interval} values'),
          onPressed: () async {
            final value = await graphSheet<int>(
              context,
              title: '${d.interval} values',
              detail: '${kind.title} · $rangeTitle',
              icon: Icons.date_range_rounded,
              child: ListView.builder(
                itemCount: keys.length,
                itemBuilder: (ctx, i) {
                  final k = keys[keys.length - 1 - i];
                  return GraphRow(
                    active: k == picked,
                    child: ListTile(
                      trailing: Icon(
                        k == picked
                            ? Icons.check_circle_rounded
                            : Icons.chevron_right_rounded,
                      ),
                      title: Text(tick(k)),
                      selected: k == picked,
                      subtitle: Text(
                        paired
                            ? 'Income  ${format.format(values[k] ?? 0)}\nExpenses  ${format.format(d.expenses[k] ?? 0)}'
                            : format.format(values[k] ?? 0),
                      ),
                      onTap: () => Navigator.pop(ctx, k),
                    ),
                  );
                },
              ),
            );
            if (mounted && value != null)
              setState(() {
                offset = ((keys.length - 1 - keys.indexOf(value)) ~/ 12) * 12;
                picked = value;
              });
          },
        ),
      ],
    );
  }
}
