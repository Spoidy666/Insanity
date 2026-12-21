import 'package:flutter/material.dart';
import '../Widgets/Transaction/smart_period.dart';
import '../Model/transaction_model.dart';
import 'ledger_page.dart';

final walletFilterNotifier = SmartFilter();

class WalletPage extends StatelessWidget {
  const WalletPage({super.key, this.query});
  final String? query;
  @override
  Widget build(BuildContext context) =>
      LedgerPage(type: Type.income, period: walletFilterNotifier, query: query);
}
