import 'package:flutter/material.dart';
import '../Widgets/Transaction/smart_period.dart';
import '../Model/transaction_model.dart';
import 'ledger_page.dart';

final paymentsFilterNotifier = SmartFilter();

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
