import 'Bloc/recurring.dart';
import 'Bloc/savings_cubit.dart';
import 'Database/savings_store.dart';
import 'Bloc/Settings/customization.dart';
import 'package:spring_autumn/Theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spring_autumn/Bloc/Settings/font_size.dart';
import 'package:spring_autumn/Bloc/currency/currency_cubit.dart';
import 'package:spring_autumn/Bloc/profile/profile_cubit.dart';
import 'package:spring_autumn/Bloc/theme_state.dart';
import 'package:spring_autumn/Bloc/transactions/transaction__event.dart';
import 'package:spring_autumn/Bloc/transactions/transaction_bloc.dart';
import 'package:spring_autumn/Database/database_helper.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:spring_autumn/Pages/main_page.dart';
import 'package:spring_autumn/Theme/glass.dart';

late Method defaultMethod;
@pragma('vm:entry-point')
Future<void> recurringWorker() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initializeDatabase(background: true);
    try {
      await recurring.process(DateTime.now());
      await checkAlerts();
    } finally {
      await ledgerDatabase.close();
    }
  } catch (e) {
    debugPrint('Recurring background check failed: $e');
  } finally {
    await reminders.invokeMethod<void>('finished');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadGlassConfig();
  await initializeDatabase();
  final prefs = await SharedPreferences.getInstance();
  final value = prefs.getString('default_method');
  defaultMethod = Method.values.firstWhere(
    (e) => e.name == value,
    orElse: () => Method.cash,
  );

  runApp(MyApp(preferences: prefs));
}

class MyApp extends StatelessWidget {
  final SharedPreferences? preferences;
  const MyApp({super.key, this.preferences});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeBloc>(
          create: (_) => ThemeBloc(preferences: preferences),
        ),
        BlocProvider(create: (_) => CurrencyCubit()),
        BlocProvider(create: (_) => ProfileCubit()),
        BlocProvider(create: (_) => FontSizeCubit(preferences)),
        BlocProvider(create: (_) => CustomizationCubit(preferences)),
        BlocProvider<TransactionBloc>(
          create: (_) => TransactionBloc()..add(LoadTransactions()),
        ),
        BlocProvider(
          create: (ctx) => SavingsCubit(
            SavingsStore(ledgerDatabase),
            ctx.read<TransactionBloc>(),
          ),
        ),
      ],
      child: BlocBuilder<ThemeBloc, ThemeState>(
        builder: (context, state) {
          final base = state.themeData;
          final corners = BorderRadius.circular(context.panelRadius);
          final shape = RoundedRectangleBorder(borderRadius: corners);
          return MaterialApp(
            theme: base.copyWith(
              dialogTheme: base.dialogTheme.copyWith(shape: shape),
              bottomSheetTheme: base.bottomSheetTheme.copyWith(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: corners.topLeft),
                ),
                surfaceTintColor: Colors.transparent,
              ),
              snackBarTheme: base.snackBarTheme.copyWith(shape: shape),
              chipTheme: base.chipTheme.copyWith(shape: shape),
              cardTheme: base.cardTheme.copyWith(shape: shape),
              inputDecorationTheme: base.inputDecorationTheme.copyWith(
                border: OutlineInputBorder(borderRadius: corners),
              ),
            ),
            builder: (context, child) => BlocBuilder<FontSizeCubit, double>(
              builder: (context, percent) {
                final media = MediaQuery.of(context);
                return MediaQuery(
                  data: media.copyWith(
                    textScaler: percent == 100
                        ? media.textScaler
                        : AppTextScaler(media.textScaler, percent / 100),
                  ),
                  child: child!,
                );
              },
            ),
            themeAnimationDuration: Motion.time(context, 280),
            themeAnimationCurve: Motion.ease,
            home: const ScheduleRunner(child: MainPage()),
          );
        },
      ),
    );
  }
}
