import 'Custom/settings_panel.dart';
import 'package:spring_autumn/Widgets/Custom/choice_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Widgets/Custom/custom_snackbar.dart';

class CurrencySelectorTile extends StatelessWidget {
  const CurrencySelectorTile({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CurrencyCubit, AppCurrency>(
      builder: (context, selectedCurrency) {
        return SettingsRow(
          icon: selectedCurrency.icon,
          title: 'Currency',
          value: selectedCurrency.code,
          onTap: () async {
            final next = await chooseOption<AppCurrency>(
              context,
              title: 'Currency',
              selected: selectedCurrency,
              choices: {
                for (final v in AppCurrency.values)
                  v: '${v.code} (${v.symbol})',
              },
              icon: (v) => v.icon,
            );
            if (context.mounted && next != null && next != selectedCurrency) {
              context.read<CurrencyCubit>().changeCurrency(next);
              CustomSnackbar.show(
                context,
                message: 'Currency changed to ${next.code}',
                type: SnackbarType.success,
              );
            }
          },
        );
      },
    );
  }
}
