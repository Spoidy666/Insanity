import 'release_sheet.dart';
import 'package:spring_autumn/Widgets/Transaction/category_icons.dart';
import 'package:spring_autumn/Widgets/Custom/choice_sheet.dart';
import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:spring_autumn/Theme/app_type.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:spring_autumn/Theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'transaction_controls.dart';
import 'package:spring_autumn/Bloc/transactions/transaction__event.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_bloc.dart';
import 'package:spring_autumn/Database/database_helper.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'package:spring_autumn/Widgets/Custom/custom_snackbar.dart';
import 'package:spring_autumn/Widgets/Custom/custom_text_field.dart';

class EditTransactionSheet extends StatefulWidget {
  final TransactionModel transaction;

  const EditTransactionSheet({super.key, required this.transaction});

  @override
  State<EditTransactionSheet> createState() => _EditTransactionSheetState();
}

class _EditTransactionSheetState extends State<EditTransactionSheet> {
  bool _savingTransaction = false;
  late final TextEditingController titleController;
  late final TextEditingController amountController;
  late final TextEditingController notesController;

  late Type selectedType;
  late Method selectedMethod;
  String? account;
  late String selectedCategory;
  late DateTime selectedDate;

  List<Map<String, Object?>> categories = [];

  @override
  void initState() {
    super.initState();

    final tx = widget.transaction;

    titleController = TextEditingController(text: tx.title);
    amountController = TextEditingController(text: tx.amount.toString());
    notesController = TextEditingController(text: tx.notes);

    selectedType = tx.type;
    selectedMethod = tx.method;
    account = tx.accountId;
    selectedCategory = tx.categoryId;
    selectedDate = DateTime.fromMillisecondsSinceEpoch(tx.transactionTimestamp);

    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final result = await getAllCategories();
    if (!mounted) return;
    setState(() => categories = result);
  }

  @override
  void dispose() {
    titleController.dispose();
    amountController.dispose();
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: Motion.time(context, 130),
        curve: Motion.ease,
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
          left: 16,
          right: 16,
          top: 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: SizedBox(
                  width: 40,
                  height: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.grey,
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'Edit Transaction',
                style: TextStyle(
                  fontSize: AppType.section,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 16),

              CustomTextField(
                controller: titleController,
                label: "Title",
                keyType: TextInputType.text,
              ),

              const SizedBox(height: 10),

              CustomTextField(
                controller: amountController,
                keyType: TextInputType.number,
                label: "Amount",
              ),

              const SizedBox(height: 12),

              TransactionTypeSelector(
                selectedType: selectedType,
                onChanged: (t) => setState(() => selectedType = t),
              ),
              const SizedBox(height: 15),

              ChoiceField<String>(
                title: 'Account',
                value: account ?? defaultAccount(selectedMethod.name),
                choices: activeAccounts,
                onChanged: (v) => setState(() => account = v),
              ),
              const SizedBox(height: 15),
              ChoiceField<Method>(
                title: 'Payment method',
                value: selectedMethod,
                choices: {
                  for (final m in Method.values)
                    m: m == Method.upi ? 'UPI' : m.displayName,
                },
                icon: (v) => choiceIcon(v.name),
                onChanged: (v) => setState(() => selectedMethod = v),
              ),
              const SizedBox(height: 12),
              CategoryField(
                rows: categories,
                selected: selectedCategory,
                onChanged: (v) => setState(() => selectedCategory = v),
                reload: _loadCategories,
              ),

              const SizedBox(height: 12),

              TransactionDateField(
                selectedDate: selectedDate,
                onChanged: (date) => setState(() => selectedDate = date),
              ),
              CustomTextField(
                controller: notesController,
                label: "Notes (Optional)",
                keyType: TextInputType.multiline,
              ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: CustomButtonOne(
                  text: "Update Transaction",
                  onTap: _saveChanges,
                ),
              ),

              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveChanges() async {
    final amount = double.tryParse(amountController.text.trim());

    if (titleController.text.trim().isEmpty || amount == null || amount <= 0) {
      CustomSnackbar.show(context, message: "Invalid input");
      return;
    }

    final updated = widget.transaction.copyWith(
      title: titleController.text.trim(),
      amount: amount,
      notes: notesController.text.trim(),
      type: selectedType,
      method: selectedMethod,
      accountId: account ?? defaultAccount(selectedMethod.name),
      categoryId: selectedCategory,
      transactionTimestamp: DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
      ).millisecondsSinceEpoch,
    );

    final bloc = context.read<TransactionBloc>();
    if (_savingTransaction) return;
    _savingTransaction = true;
    try {
      if (!await saveWithSavings(
        context,
        (release) => updateTransaction(updated, release: release),
      ))
        return;
    } on MoneyError catch (e) {
      if (context.mounted) CustomSnackbar.show(context, message: e.message);
      return;
    } catch (_) {
      if (context.mounted)
        CustomSnackbar.show(context, message: 'Could not save transaction.');
      return;
    } finally {
      _savingTransaction = false;
    }
    if (!bloc.isClosed)
      bloc.add(
        TransactionUpdated(
          transactionRow(widget.transaction),
          transactionRow(updated),
        ),
      );
    if (!mounted) return;
    if (context.settings.enabled(Option.haptics)) HapticFeedback.lightImpact();
    Navigator.pop(context);
    CustomSnackbar.show(
      context,
      message: 'Transaction updated',
      duration: const Duration(milliseconds: 1400),
      type: SnackbarType.success,
    );
  }
}
