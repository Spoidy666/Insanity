import '../../Database/ledger_queries.dart';

abstract class TransactionState {}

class TransactionLoading extends TransactionState {}

class TransactionFailure extends TransactionState {}

class TransactionLoaded extends TransactionState {
  final Map<String, String> categoryMap;
  final Totals totals;
  final bool refreshFailed;
  TransactionLoaded(
    this.totals,
    this.categoryMap, {
    this.refreshFailed = false,
  });
  double get cash => totals.cash;
  double get card => totals.card;
  double get upi => totals.upi;
}
