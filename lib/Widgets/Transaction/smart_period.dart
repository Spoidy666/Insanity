import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Bloc/transactions/transaction_bloc.dart';
import '../../Bloc/transactions/transaction_state.dart';
import '../../Database/ledger_queries.dart';
import '../../Model/transaction_model.dart';

/// null is also an explicit All time selection, so track the override separately.
class SmartFilter extends ValueNotifier<DateFilter?> {
  SmartFilter() : super(null);
  DateTime? month;
  String? policy;
  bool manual = false;
  @override
  set value(DateFilter? next) {
    manual = true;
    super.value = next;
  }

  void configure(DateTime start, String mode) {
    if (start == month && policy == mode) return;
    month = start;
    policy = mode;
    manual = false;
    super.value = mode == 'Current month'
        ? DateFilter(start, DateFilterMode.month)
        : null;
  }

  void found(DateTime start) {
    if (!manual &&
        month == start &&
        value == null &&
        policy == 'Smart monthly') {
      super.value = DateFilter(start, DateFilterMode.month);
    }
  }
}

class PeriodBuilder extends StatefulWidget {
  const PeriodBuilder({
    super.key,
    required this.valueListenable,
    required this.builder,
    this.type,
  });
  final ValueNotifier<DateFilter?> valueListenable;
  final ValueWidgetBuilder<DateFilter?> builder;
  final Type? type;
  @override
  State<PeriodBuilder> createState() => _PeriodBuilderState();
}

class _PeriodBuilderState extends State<PeriodBuilder>
    with WidgetsBindingObserver {
  Timer? timer;
  int token = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.valueListenable is SmartFilter) {
      context.watch<TransactionBloc>();
      context.watch<CustomizationCubit?>();
      check();
    }
  }

  void check() {
    final period = widget.valueListenable;
    if (period is! SmartFilter) return;
    final now = DateTime.now(), start = DateTime(now.year, now.month);
    final key = ++token;
    timer?.cancel();
    timer = Timer(DateTime(now.year, now.month + 1).difference(now), check);
    final bloc = context.read<TransactionBloc>();
    period.configure(start, context.settings[Option.period] as String);
    if (bloc.state is! TransactionLoaded ||
        period.policy != 'Smart monthly' ||
        period.manual ||
        period.value != null)
      return;
    final scope = scopeFor(
      widget.type?.name,
      DateFilter(start, DateFilterMode.month),
    );
    bloc
        .count(scope)
        .then(
          (n) {
            if (mounted && token == key && n > 0) period.found(start);
          },
          onError: (Object _) {
            /* Keep history accessible until the next refresh. */
          },
        );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<DateFilter?>(
    valueListenable: widget.valueListenable,
    builder: widget.builder,
  );
}
