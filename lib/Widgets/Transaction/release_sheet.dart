import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../Bloc/currency/currency_cubit.dart';
import '../../Database/savings_store.dart';
import '../../Theme/app_type.dart';
import '../../Theme/motion.dart';
import '../Custom/custom_button_one.dart';
import '../Custom/custom_text_field.dart';

Future<bool> saveWithSavings(
  BuildContext context,
  Future<void> Function(Release?) write,
) async {
  try {
    await write(null);
    return true;
  } on ReleaseRequest catch (request) {
    if (!context.mounted) return false;
    final parts = await showModalBottomSheet<Map<String, int>>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      sheetAnimationStyle: Motion.sheet(context),
      builder: (_) => ReleaseSheet(request),
    );
    if (parts == null || !context.mounted) return false;
    await write((account: request.account, parts: parts));
    return true;
  }
}

class ReleaseSheet extends StatefulWidget {
  final ReleaseRequest request;
  const ReleaseSheet(this.request, {super.key});
  @override
  State<ReleaseSheet> createState() => _ReleaseSheetState();
}

class _ReleaseSheetState extends State<ReleaseSheet> {
  late final inputs = {
    for (final id in widget.request.goals.keys) id: TextEditingController(),
  };
  @override
  void dispose() {
    for (final c in inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  int cents(String raw) {
    if (raw.isEmpty) return 0;
    if (!RegExp(r'^[0-9]{1,12}([.][0-9]{0,2})?$').hasMatch(raw)) return -1;
    final parts = raw.split('.');
    return int.parse(parts.first) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final format = context.watch<CurrencyCubit>().state.moneyFormat();
    String money(int n) => format.format(n / 100);
    final amounts = {
      for (final e in inputs.entries) e.key: cents(e.value.text.trim()),
    };
    final valid = amounts.entries.every(
      (e) => e.value >= 0 && e.value <= r.goals[e.key]!.held,
    );
    final remaining = r.needed - amounts.values.fold<int>(0, (n, v) => n + v);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Use savings?', style: AppType.pageTitle),
          Text(
            '${r.name} needs ${money(r.needed)} more in available funds. Choose how much to withdraw from each goal.',
          ),
          for (final e in r.goals.entries) ...[
            const SizedBox(height: 16),
            Text(
              '${e.value.name}  ·  ${money(e.value.held)} saved',
              style: AppType.tileTitle,
            ),
            const SizedBox(height: 6),
            TextField(
              controller: inputs[e.key],
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              decoration: formDecoration(context, 'Release amount').copyWith(
                suffixIcon: IconButton(
                  tooltip: 'Fill remaining',
                  icon: const Icon(Icons.playlist_add_check),
                  onPressed: () => setState(() {
                    final n = (remaining + amounts[e.key]!).clamp(
                      0,
                      e.value.held,
                    );
                    inputs[e.key]!.text = (n / 100).toStringAsFixed(2);
                  }),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            !valid
                ? 'Check amounts against each saved balance.'
                : remaining <= 0
                ? 'Releasing ${money(r.needed - remaining)}\nAvailable after payment  ${money(-remaining)}\nSavings remaining  ${money(r.goals.values.fold<int>(0, (sum, g) => sum + g.held) - r.needed + remaining)}'
                : 'Still needed  ${money(remaining)}',
            style: AppType.tileTitle,
          ),
          const SizedBox(height: 12),
          CustomButtonOne(
            text: 'Withdraw and save transaction',
            onTap: !valid || remaining > 0
                ? null
                : () => Navigator.pop(context, {
                    for (final e in amounts.entries)
                      if (e.value > 0) e.key: e.value,
                  }),
          ),
          CustomButtonOne(
            text: 'Cancel',
            type: ButtonType.inline,
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
