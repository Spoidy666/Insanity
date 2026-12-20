import 'package:flutter/material.dart';
import '../Model/transaction_model.dart';
import 'ledger_page.dart';

final walletFilterNotifier = ValueNotifier<DateFilter?>(null);

class WalletPage extends StatelessWidget {
  const WalletPage({super.key, this.query});
  final String? query;
  @override
  Widget build(BuildContext context) =>
      LedgerPage(type: Type.income, period: walletFilterNotifier, query: query);
}
