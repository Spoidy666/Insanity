import 'package:shared_preferences/shared_preferences.dart';
import '../../Database/savings_store.dart';
import '../../Model/transaction_model.dart';

enum AccountMode { fixed, last, ask }

final payments = PaymentPreferences();

class PaymentPreferences {
  SharedPreferences? _prefs;
  Method method = Method.cash;

  void load(SharedPreferences prefs) {
    _prefs = prefs;
    method = Method.values.firstWhere(
      (m) => m.name == prefs.getString('default_method'),
      orElse: () => Method.cash,
    );
  }

  AccountMode mode(Method m) => AccountMode.values.firstWhere(
    (v) => v.name == _prefs?.getString('payment_mode_${m.name}'),
    orElse: () => AccountMode.fixed,
  );

  String? selected(Method m, Map<String, String> active) {
    final selection = mode(m);
    if (selection == AccountMode.ask) return null;
    final id = selection == AccountMode.last
        ? _prefs?.getString('last_account_${m.name}')
        : _prefs?.getString('fixed_account_${m.name}') ??
              defaultAccount(m.name);
    return active.containsKey(id) ? id : null;
  }

  Future<void> save(
    Method primary,
    Map<Method, AccountMode> modes,
    Map<Method, String?> fixed,
  ) async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    for (final entry in modes.entries) {
      final m = entry.key;
      if (entry.value == AccountMode.fixed && fixed[m] != null) {
        await prefs.setString('fixed_account_${m.name}', fixed[m]!);
      }
      await prefs.setString('payment_mode_${m.name}', entry.value.name);
    }
    await prefs.setString('default_method', primary.name);
    method = primary;
  }

  // A preference failure must never trigger a second ledger write.
  Future<void> remember(Method m, String id) async {
    try {
      await _prefs?.setString('last_account_${m.name}', id);
    } catch (_) {
      // The completed transaction is still valid.
    }
  }
}
