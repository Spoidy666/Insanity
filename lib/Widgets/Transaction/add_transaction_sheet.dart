import 'release_sheet.dart';
import 'package:spring_autumn/Widgets/Transaction/category_icons.dart';
import '../../Bloc/Settings/payment_preferences.dart';
import '../default_payment_method.dart';
import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:spring_autumn/Theme/app_type.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:spring_autumn/Theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'transaction_controls.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_event.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_bloc.dart';
import 'package:spring_autumn/Database/database_helper.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:spring_autumn/Widgets/Custom/custom_button_one.dart';
import 'package:spring_autumn/Widgets/Custom/custom_snackbar.dart';
import 'package:spring_autumn/Widgets/Custom/custom_text_field.dart';
import 'package:uuid/uuid.dart';

class AddTransactionSheet extends StatefulWidget {
  final Type defaultType;
  const AddTransactionSheet({super.key, this.defaultType = Type.expense});

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  bool _savingTransaction = false;
  final titleController = TextEditingController();
  final amountController = TextEditingController();
  final notesController = TextEditingController();

  late Type selectedType;
  late Method selectedMethod;
  String? account;

  String? selectedCategory;
  DateTime selectedDate = DateTime.now();
  bool timePicked = false;

  List<Map<String, Object?>> categories = [];

  @override
  void initState() {
    super.initState();
    selectedType = widget.defaultType;
    selectedMethod = payments.method;
    account = payments.selected(selectedMethod, activeAccounts);
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final result = await entryCategories();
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
                'Add Transaction',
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
              SizedBox(height: 10),
              CustomTextField(
                controller: amountController,
                keyType: TextInputType.number,
                label: "Amount",
              ),

              const SizedBox(height: 10),
              TransactionTypeSelector(
                selectedType: selectedType,
                onChanged: (t) => setState(() => selectedType = t),
              ),
              const SizedBox(height: 15),
              PaymentFields(
                method: selectedMethod,
                account: account,
                onChanged: (m, id) => setState(() {
                  selectedMethod = m;
                  account = id;
                }),
              ),
              const SizedBox(height: 12),
              CategoryField(
                rows: categories,
                selected: selectedCategory,
                onChanged: (v) => setState(() => selectedCategory = v),
                reload: _loadCategories,
              ),

              Align(
                alignment: Alignment.centerLeft,
                child: CustomButtonOne(
                  type: ButtonType.inline,
                  icon: Icons.add,
                  text: 'Add Category',
                  onTap: () async {
                    final newCategoryId = await showModalBottomSheet<String>(
                      context: context,
                      sheetAnimationStyle: Motion.sheet(context),
                      isScrollControlled: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(
                            context.settings.number(Option.corners),
                          ),
                        ),
                      ),
                      builder: (_) => const AddCategorySheet(),
                    );

                    if (newCategoryId != null) {
                      await _loadCategories();
                      if (mounted)
                        setState(() => selectedCategory = newCategoryId);
                    }
                  },
                ),
              ),

              const SizedBox(height: 8),
              TransactionDateField(
                selectedDate: selectedDate,
                onTimePicked: () => timePicked = true,
                onChanged: (date) => setState(() => selectedDate = date),
              ),
              CustomTextField(
                controller: notesController,
                keyType: TextInputType.multiline,

                label: "Notes (Optional)",
              ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: CustomButtonOne(
                  text: "Save Transaction",
                  onTap: () async {
                    if (titleController.text.trim().isEmpty) {
                      CustomSnackbar.show(
                        context,
                        message: "Enter the title",
                        top: true,
                      );

                      return;
                    }

                    if (amountController.text.trim().isEmpty) {
                      CustomSnackbar.show(
                        context,
                        message: "Enter the amount",
                        top: true,
                      );

                      return;
                    }
                    if (selectedCategory == null) {
                      CustomSnackbar.show(
                        context,
                        message: "Select a Category",
                        top: true,
                      );

                      return;
                    }

                    final amount = double.tryParse(amountController.text);
                    if (amount == null || amount <= 0) {
                      CustomSnackbar.show(
                        context,
                        message: "The Amount should be above 0",
                        top: true,
                      );

                      return;
                    }

                    if (!activeAccounts.containsKey(account)) {
                      CustomSnackbar.show(
                        context,
                        message: 'Select an active account.',
                      );
                      return;
                    }
                    final transaction = TransactionModel(
                      id: const Uuid().v4(),
                      title: titleController.text.trim(),
                      categoryId: selectedCategory!,
                      notes: notesController.text.trim().isEmpty
                          ? ""
                          : notesController.text.trim(),
                      amount: amount,
                      type: selectedType,
                      method: selectedMethod,
                      accountId: account!,
                      transactionTimestamp:
                          (timePicked
                                  ? selectedDate
                                  : DateTime.now().copyWith(
                                      year: selectedDate.year,
                                      month: selectedDate.month,
                                      day: selectedDate.day,
                                    ))
                              .millisecondsSinceEpoch,
                      createdAt: DateTime.now().millisecondsSinceEpoch,
                    );

                    final bloc = context.read<TransactionBloc>();
                    if (_savingTransaction) return;
                    _savingTransaction = true;
                    try {
                      if (!await saveWithSavings(
                        context,
                        (release) =>
                            insertATransaction(transaction, release: release),
                      ))
                        return;
                      await payments.remember(
                        transaction.method,
                        transaction.accountId!,
                      );
                    } on MoneyError catch (e) {
                      if (context.mounted)
                        CustomSnackbar.show(context, message: e.message);
                      return;
                    } catch (_) {
                      if (context.mounted)
                        CustomSnackbar.show(
                          context,
                          message: 'Could not save transaction.',
                        );
                      return;
                    } finally {
                      _savingTransaction = false;
                    }
                    if (!bloc.isClosed)
                      bloc.add(TransactionAdded(transactionRow(transaction)));
                    if (!context.mounted) return;
                    if (context.settings.enabled(Option.haptics))
                      HapticFeedback.lightImpact();
                    Navigator.pop(context);
                    CustomSnackbar.show(
                      context,
                      message: 'Transaction saved',
                      duration: const Duration(milliseconds: 1400),
                      type: SnackbarType.success,
                    );
                  },
                ),
              ),

              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class AddCategorySheet extends StatefulWidget {
  const AddCategorySheet({super.key});

  @override
  State<AddCategorySheet> createState() => _AddCategorySheetState();
}

class _AddCategorySheetState extends State<AddCategorySheet> {
  final controller = TextEditingController();
  String? iconKey;
  bool saving = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedPadding(
      duration: Motion.time(context, 130),
      curve: Motion.ease,
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add Category',
                style: TextStyle(
                  fontSize: AppType.section,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: controller,
                label: 'Category Name',
                keyType: TextInputType.text,
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (_, text, _) => CategoryIconGrid(
                  name: text.text,
                  selected: iconKey,
                  onChanged: (key) => setState(() => iconKey = key),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: CustomButtonOne(
                  text: 'Save',
                  onTap: saving
                      ? null
                      : () async {
                          final name = controller.text.trim();

                          if (name.isEmpty) {
                            CustomSnackbar.show(
                              context,
                              message: 'Enter category name',
                            );
                            return;
                          }

                          setState(() => saving = true);
                          try {
                            final existing = await getCategoryByName(name);
                            if (existing == null)
                              await insertCategory(name, iconKey: iconKey);
                            final category =
                                existing ?? await getCategoryByName(name);
                            if (!context.mounted) return;
                            if (existing != null)
                              CustomSnackbar.show(
                                context,
                                message:
                                    'Using the existing category and its icon',
                              );
                            Navigator.pop(context, category?['id']);
                          } catch (_) {
                            if (!context.mounted) return;
                            setState(() => saving = false);
                            CustomSnackbar.show(
                              context,
                              message: 'Could not save the category',
                              type: SnackbarType.error,
                            );
                          }
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
