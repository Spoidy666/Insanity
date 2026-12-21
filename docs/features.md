# Features

This guide describes behavior present in the current Flutter source. Names below follow the app's page labels.

## Transactions and accounts

Home, Wallet and Expenses show ledger entries. Add or edit an entry with its title, amount, income/expense type, payment method (cash, card or UPI), account, category, date/time and optional notes. Transaction lists support text search, date selection and advanced category/payment-method filtering. Home also shows a balance summary. Wallet and Expenses use the same ledger page with their own page state.

Accounts have a name, kind (cash, bank or wallet), opening balance and activity. The database starts with **Cash** and **Unassigned bank**. Account transfers are recorded separately from income and expense entries. Accounts can be archived subject to the app's balance and reserved-savings checks.

## Savings

Savings lets the user create named savings goals, optionally set a target or installment plan, assign an account, and add or withdraw amounts with a date and note. Goals show their recorded contributions and can be paused, completed or archived. Savings are reserved against the selected account balance; the app checks that withdrawals and other ledger changes do not leave reserved savings unfunded. The transaction release flow can ask which eligible savings to release to cover a shortfall.

## Recurring

Recurring schedules store a title, amount, type, payment method, account, category, start date and repeat interval in days, weeks, months or years. Schedules can be edited, paused or deleted. A due occurrence may be recorded, skipped, or have its amount changed. Depending on its schedule settings and available funds, an occurrence can be automatic, pending review or blocked. Notification reminders are configurable in the app; Android notification permission and background scheduling affect delivery.

## Debts and loans

The **Debts & Loans** page tracks money lent to or borrowed from a person or bank record. An agreement can include a due date, reminder and interest/fee terms. Later advances and repayments are attached to the agreement, so its history and remaining amount are shown together. The feature creates corresponding ledger transactions under its debt-related categories; see [Debts and loans](debts-and-loans.md) for how principal and interest are treated in reports.

## Graph View

Graph View has Overview, Income, Expenses and Savings tabs. The displayed chart set can be reordered and shown or hidden from the page controls, and the date filter scopes the report. The current chart layout defines: Overview (Income vs expenses, Net cash flow, Balance over time, Net worth, Net principal outstanding, Principal by person, Loan interest); Income (Category share, By amount, Trend, By account); Expenses (Category share, By amount, Trend, Spending calendar, Payment methods, By account, Category trends, Recurring vs other); and Savings (Savings growth, Goal progress). Which charts appear depends on the saved layout.

## Currency converter

The converter uses the currency selected in Settings as its initial source currency. It can convert between currencies in its supported currency list, show a rates table and store favorite pairs. Internet access is off until enabled in **Settings > Security**. When enabled, the app requests the public Frankfurter rate table only while the converter is visible and the app is resumed. Saved rates can be used offline; see [Privacy and data](privacy.md).

## Settings and customization

Settings includes currency, default payment method, reminders, category icon management, CSV import/export, profile fields, About and customization. Customization controls home layout, transaction tiles, grouping, chart arrangement, gestures, typography, theme and optional glass effects. Glass effects can be toggled separately for navigation, floating buttons, buttons, snackbars and the drawer.

## Import and export

Settings can import and export transaction CSV data. Import skips invalid or duplicate rows and can match or create categories and accounts. Export is a transaction-ledger CSV; it is a user-initiated file/share operation, not an automatic cloud backup. Check [Privacy and data](privacy.md) before sharing an export.

## SMS Entry

SMS Entry is Android-only in the current UI. It has Disabled, Assisted and Automatic modes, options for transaction-note detail, account identification, merchant mappings, detected-entry review and history cleanup. Behavior depends on the message parser and safety checks; see [SMS Entry](sms-entry.md).
