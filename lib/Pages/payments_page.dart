import 'package:flutter/material.dart';
import '../Model/transaction_model.dart';
import 'ledger_page.dart';

final paymentsFilterNotifier = ValueNotifier<DateFilter?>(null);

class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key, this.query});
  final String? query;
  @override
  Widget build(BuildContext context) => LedgerPage(
    type: Type.expense,
    period: paymentsFilterNotifier,
    query: query,
  );
}
