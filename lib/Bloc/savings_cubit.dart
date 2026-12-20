import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../Database/savings_store.dart';
import '../Model/savings.dart';
import 'transactions/transaction_bloc.dart';
import 'transactions/transaction_state.dart';

class SavingsCubit extends Cubit<Future<Overview>> with WidgetsBindingObserver {
  final SavingsStore store;
  late final StreamSubscription<TransactionState> _sub;
  Timer? _timer;
  SavingsCubit(this.store, TransactionBloc ledger) : super(store.overview()) {
    _sub = ledger.stream
        .where((s) => s is TransactionLoaded)
        .listen((_) => refresh());
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }
  void _schedule() {
    final now = DateTime.now();
    _timer?.cancel();
    _timer = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      () {
        refresh();
        _schedule();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
      _schedule();
    }
  }

  void refresh() {
    if (!isClosed) emit(store.overview());
  }

  @override
  Future<void> close() async {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    await _sub.cancel();
    await super.close();
  }
}
