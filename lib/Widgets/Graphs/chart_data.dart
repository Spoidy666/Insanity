import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../Bloc/transactions/transaction_bloc.dart';
import '../../Bloc/transactions/transaction_state.dart';
import '../../Database/ledger_queries.dart';

class ChartData<T> extends StatefulWidget {
  const ChartData({super.key, required this.load, required this.builder});
  final Future<T> Function(TransactionBloc) load;
  final Widget Function(T, Map<String, String>) builder;
  @override
  State<ChartData<T>> createState() => _ChartDataState<T>();
}

class _ChartDataState<T> extends State<ChartData<T>> {
  @override
  Widget build(BuildContext context) {
    final state = context.watch<TransactionBloc>().state;
    if (state is! TransactionLoaded) return const SizedBox.shrink();
    return FutureBuilder<T>(
      future: widget.load(context.read<TransactionBloc>()),
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return Center(
            child: TextButton(
              onPressed: () => setState(() {}),
              child: const Text('Retry chart'),
            ),
          );
        if (!snapshot.hasData)
          return const SizedBox(
            height: 80,
            child: Center(child: LinearProgressIndicator()),
          );
        return widget.builder(snapshot.requireData, state.categoryMap);
      },
    );
  }
}

Widget categoryChart(
  Scope scope,
  Widget Function(Map<String, double>) builder,
) {
  return ChartData<Map<String, double>>(
    key: ValueKey(scope),
    load: (bloc) => bloc.categories(scope),
    builder: (totals, names) {
      final result = <String, double>{};
      for (final entry in totals.entries) {
        final label = names[entry.key] ?? 'Unknown';
        result[label] = (result[label] ?? 0) + entry.value;
      }
      return builder(result);
    },
  );
}
