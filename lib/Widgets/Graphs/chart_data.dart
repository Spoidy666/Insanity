import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'package:spring_autumn/Theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../Bloc/transactions/transaction_bloc.dart';
import '../../Bloc/transactions/transaction_state.dart';
import '../../Bloc/Settings/customization.dart';

class ChartData<T> extends StatefulWidget {
  const ChartData({
    super.key,
    required this.load,
    required this.builder,
    this.loadingHeight = 0,
  });
  final double loadingHeight;
  final Future<T> Function(TransactionBloc) load;
  final Widget Function(BuildContext, T, Map<String, String>) builder;
  @override
  State<ChartData<T>> createState() => _ChartDataState<T>();
}

class _ChartDataState<T> extends State<ChartData<T>>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = context.watch<TransactionBloc>().state;
    final placeholder = SizedBox(height: widget.loadingHeight);
    if (state is TransactionLoading) return placeholder;
    if (state is! TransactionLoaded) return const SizedBox.shrink();
    return FutureBuilder<T>(
      future: widget.load(context.read<TransactionBloc>()),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: CustomButtonOne(
              text: 'Retry chart',
              type: ButtonType.inline,
              onTap: () => setState(() {}),
            ),
          );
        }
        if (!snapshot.hasData) return placeholder;
        // FutureBuilder retains the previous plot during a filter change.
        // Don't let its breakdown open against the newly selected period.
        final pending = snapshot.connectionState != ConnectionState.done;
        final animate = context
            .watchSection(Section.charts)
            .enabled(Option.animateCharts);
        return IgnorePointer(
          ignoring: pending,
          child: AnimatedOpacity(
            opacity: pending ? .55 : 1,
            duration: animate ? Motion.press(context) : Duration.zero,
            child: Builder(
              builder: (context) => widget.builder(
                context,
                snapshot.requireData,
                state.categoryMap,
              ),
            ),
          ),
        );
      },
    );
  }
}
