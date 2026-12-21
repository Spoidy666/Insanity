import '../../Database/database_helper.dart' show accountNames, defaultAccount;
import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:spring_autumn/Theme/app_type.dart';
import 'package:spring_autumn/Theme/motion.dart';
import 'package:flutter/material.dart';
import '../../Pages/main_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'package:spring_autumn/Widgets/Transaction/edit_transaction_sheet.dart';
import 'package:spring_autumn/Widgets/Custom/custom_scroll_physics.dart';

void showTransactionDetailsDialog(
  BuildContext context, {
  required TransactionModel transaction,
  required String categoryName,
  String? agreement,
}) {
  showMotionDialog(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(dialogContext.panelRadius),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysicsModified(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Transaction Details",
                          style: TextStyle(
                            fontSize: AppType.section,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const Divider(height: 24),

                        _detailRow("Title", transaction.title, context),
                        const Divider(thickness: 0.3),

                        BlocBuilder<CurrencyCubit, AppCurrency>(
                          builder: (context, currency) {
                            final formatter = currency.moneyFormat();

                            return _detailRow(
                              "Amount",
                              formatter.format(transaction.amount),
                              context,
                            );
                          },
                        ),

                        const Divider(thickness: 0.3),

                        _detailRow(
                          "Type",
                          _capitalize(transaction.type.name),
                          context,
                        ),
                        const Divider(thickness: 0.3),

                        _detailRow(
                          'Account',
                          accountNames[transaction.accountId ??
                                  defaultAccount(transaction.method.name)] ??
                              'Unknown',
                          context,
                        ),
                        const Divider(thickness: .3),
                        _detailRow(
                          "Method",
                          _capitalize(transaction.method.name),
                          context,
                        ),
                        const Divider(thickness: 0.3),

                        _detailRow("Category", categoryName, context),
                        const Divider(thickness: 0.3),

                        if (transaction.notes != null)
                          _detailRow("Notes", transaction.notes!, context),

                        const Divider(thickness: 0.3),

                        _detailRow(
                          "Date",
                          DateTime.fromMillisecondsSinceEpoch(
                            transaction.transactionTimestamp,
                          ).toString().split(' ').first,
                          context,
                        ),
                        const Divider(thickness: 0.3),

                        _detailRow(
                          "Time",
                          DateTime.fromMillisecondsSinceEpoch(
                            transaction.transactionTimestamp,
                          ).toString().split(' ').last.split('.').first,
                          context,
                        ),
                        const Divider(thickness: 0.3),
                        _detailRow("id", transaction.id, context),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: CustomButtonOne(
                        text: agreement == null ? "Edit" : "Debts & Loans",
                        onTap: () {
                          Navigator.pop(dialogContext);
                          if (agreement != null) {
                            MainPage.openAgreement(context, agreement);
                            return;
                          }
                          showModalBottomSheet(
                            context: context,
                            sheetAnimationStyle: Motion.sheet(context),
                            isScrollControlled: true,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(
                                  context.settings.number(Option.corners),
                                ),
                              ),
                            ),
                            builder: (_) =>
                                EditTransactionSheet(transaction: transaction),
                          );
                        },
                      ),
                    ),

                    SizedBox(
                      width: double.infinity,
                      child: CustomButtonOne(
                        type: ButtonType.secondary,
                        text: "Close",
                        onTap: () => Navigator.pop(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _detailRow(String label, String value, BuildContext context) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.tertiary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    ),
  );
}

String _capitalize(String value) {
  return value[0].toUpperCase() + value.substring(1);
}
