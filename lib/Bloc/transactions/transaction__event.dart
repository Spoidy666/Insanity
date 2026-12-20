import '../../Database/ledger_queries.dart';

sealed class TransactionEvent {
  final TxRow? before, after;
  const TransactionEvent(this.before, this.after);
}

class LoadTransactions extends TransactionEvent {
  const LoadTransactions() : super(null, null);
}

class TransactionAdded extends TransactionEvent {
  const TransactionAdded(TxRow row) : super(null, row);
}

class TransactionDeleted extends TransactionEvent {
  const TransactionDeleted(TxRow row) : super(row, null);
}

class TransactionUpdated extends TransactionEvent {
  const TransactionUpdated(TxRow old, TxRow updated) : super(old, updated);
}

class CategoryIconChanged extends TransactionEvent {
  const CategoryIconChanged(this.id, this.iconKey) : super(null, null);
  final String id;
  final String? iconKey;
}
