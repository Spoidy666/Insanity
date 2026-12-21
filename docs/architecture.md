# Architecture and storage

Insanity is a Flutter application organized around pages, reusable widgets, state controllers and SQLite stores. Android-specific SMS receiving and reminder scheduling are implemented in Java/Kotlin and connected to Flutter through platform channels.

## Source layout

| Path | Responsibility |
| --- | --- |
| `lib/Pages/` | Main pages for ledger views, savings, recurring, loans, converter, graphs and About. |
| `lib/Settings/` | Settings, customization and SMS configuration/review pages. |
| `lib/Widgets/` | Shared controls, transaction forms, charts and import/export UI. |
| `lib/Bloc/` | Flutter Bloc/Cubit state and preferences for transactions, savings, theme, profile, currency and customization. |
| `lib/Database/` | SQLite initialization, migrations, stores, ledger queries and graph reports. |
| `lib/Model/` | Transaction, savings and loan models. |
| `lib/Theme/` | Theme, glass configuration and motion helpers. |
| `android/app/src/main/java/` | Android SMS parser/receiver, ledger bridge and reminder job. |

`MainPage` hosts six bottom-navigation pages and drawer/overlay pages such as Graph View, Currency converter, Settings, SMS Entry and Debts & Loans. The transaction, savings and recurring pages use database stores; transaction state is loaded through `TransactionBloc`, and savings through `SavingsCubit`.

## Database

`initializeDatabase` opens `transaction.db`, enables SQLite foreign keys and applies schema version 13 migrations. Core tables include transactions, categories, accounts, transfers, savings goals/entries, recurring schedules/occurrences, loan people/agreements/payments and SMS options/entries/mappings. The `account_balances` view combines opening balances, transaction movements, transfers and reserved savings. The `operating_transactions` and `loan_movements` views distinguish loan principal from operating amounts.

Existing transaction amounts are stored as floating-point major currency units. New account openings, savings entries, recurring amounts and loan charges are represented in hundredths in their respective tables. Date/time values for transactions and SMS are Unix epoch milliseconds; recurring due dates use local date strings.

## State and preferences

Theme, typography, customization, profile and payment preferences use Flutter state controllers and/or `SharedPreferences`. Converter internet consent, cached rates, favorite pairs and table visibility also use `SharedPreferences`. The ledger database remains separate from these preferences.

## Android integration

`SmsReceiver` receives the Android SMS broadcast when enabled and permitted, then delegates supported-message parsing and checks to `SmsParser`/`SmsLedger`. `MainActivity` exposes permission/status and app-info operations to Flutter. `ReminderJob` supports recurring/loan/savings reminders and the recurring worker. SMS screens are only attached to the main Android UI; non-Android builds do not show the SMS settings page.

## Reports

`ledger_queries.dart` builds scoped ledger queries for date, search, transaction type, categories and payment methods. `graph_report.dart` aggregates transaction flows, account balances, savings, loan principal, outstanding amounts and interest. Graph widgets render report data; chart layout preferences select which available charts appear by tab.
