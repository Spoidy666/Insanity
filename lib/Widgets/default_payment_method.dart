import 'package:spring_autumn/Widgets/Custom/choice_sheet.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:spring_autumn/Widgets/Custom/custom_snackbar.dart';
import 'package:spring_autumn/main.dart';

Future<void> chooseDefaultMethod(BuildContext context) async {
  final method = await chooseOption<Method>(
    context,
    title: 'Default payment method',
    selected: defaultMethod,
    confirm: 'Save',
    choices: {
      for (final m in Method.values) m: m == Method.upi ? 'UPI' : m.displayName,
    },
    icon: (v) => choiceIcon(v.name),
  );
  if (method == null) return;
  await saveDefaultMethod(method);
  defaultMethod = method;
  if (context.mounted)
    CustomSnackbar.show(
      context,
      message: 'Default method set to ${method.displayName}',
      type: SnackbarType.success,
    );
}

Future<void> saveDefaultMethod(Method method) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('default_method', method.name);
  _cachedMethod = method;
}

Method? _cachedMethod;

Future<Method> getDefaultMethod() async {
  if (_cachedMethod != null) return _cachedMethod!;

  final prefs = await SharedPreferences.getInstance();
  final value = prefs.getString('default_method');

  _cachedMethod = Method.values.firstWhere(
    (e) => e.name == value,
    orElse: () => Method.cash,
  );

  return _cachedMethod!;
}
