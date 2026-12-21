import 'package:flutter/material.dart';
import '../Bloc/Settings/payment_preferences.dart';
import '../Database/database_helper.dart';
import '../Model/transaction_model.dart';
import '../Theme/app_type.dart';
import '../Theme/motion.dart';
import 'Custom/choice_sheet.dart';
import 'Custom/custom_button_one.dart';
import 'Custom/custom_snackbar.dart';

const methodLabels = {
  Method.cash: 'Cash',
  Method.upi: 'UPI',
  Method.card: 'Card',
};

Future<void> chooseDefaultMethod(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    sheetAnimationStyle: Motion.sheet(context),
    builder: (_) => const PaymentDefaultsSheet(),
  );
}

class PaymentDefaultsSheet extends StatefulWidget {
  const PaymentDefaultsSheet({super.key});
  @override
  State<PaymentDefaultsSheet> createState() => _PaymentDefaultsSheetState();
}

class _PaymentDefaultsSheetState extends State<PaymentDefaultsSheet> {
  Method primary = payments.method;
  final modes = {for (final m in Method.values) m: payments.mode(m)};
  final fixed = {
    for (final m in Method.values) m: payments.selected(m, activeAccounts),
  };
  bool saving = false;

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await payments.save(primary, modes, fixed);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      CustomSnackbar.show(
        context,
        message: 'Could not save payment preferences.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          const Text('Payment defaults', style: AppType.pageTitle),
          ChoiceField<Method>(
            title: 'Default payment method',
            value: primary,
            choices: methodLabels,
            onChanged: (m) => setState(() => primary = m),
          ),
          const Text(
            'Choose an account for each method. You can override it on any entry. If an account is unavailable, you’ll be asked to choose one.',
            style: AppType.tileSubtitle,
          ),
          for (final m in methodLabels.keys)
            ChoiceField<Object>(
              title: '${methodLabels[m]} account',
              value: modes[m] == AccountMode.fixed ? fixed[m] : modes[m],
              choices: {
                AccountMode.ask: 'Always ask',
                AccountMode.last: 'Last used account',
                ...activeAccounts,
              },
              onChanged: (v) => setState(() {
                modes[m] = v is AccountMode ? v : AccountMode.fixed;
                if (v is String) fixed[m] = v;
              }),
            ),
          CustomButtonOne(text: 'Save', onTap: saving ? null : save),
        ],
      ),
    ),
  );
}

class PaymentFields extends StatelessWidget {
  const PaymentFields({
    super.key,
    required this.method,
    required this.account,
    required this.onChanged,
  });
  final Method method;
  final String? account;
  final void Function(Method, String?) onChanged;
  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      ChoiceField<Method>(
        title: 'Payment method',
        value: method,
        choices: methodLabels,
        icon: (m) => choiceIcon(m.name),
        onChanged: (m) {
          if (m != method) onChanged(m, payments.selected(m, activeAccounts));
        },
      ),
      ChoiceField<String>(
        title: 'Account',
        value: activeAccounts.containsKey(account) ? account : null,
        choices: activeAccounts,
        onChanged: (id) => onChanged(method, id),
      ),
    ],
  );
}
