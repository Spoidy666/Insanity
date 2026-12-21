# Getting started

This guide reflects the current Android and Flutter setup in the repository. Insanity's Android label is `Insanity`; the Gradle application ID is currently `com.example.spring_autumn`.

## Install an APK

1. Download an APK asset from [GitHub Releases](https://github.com/Spoidy666/Insanity/releases), if a release is available. A source-code archive is not an installable APK.
2. Open the APK. If Android asks, allow installs from that browser or file manager in its **Install unknown apps** setting, then return to the installer.
3. Keep Google Play Protect enabled and review its scan or warning. Do not assume that pausing protection is required. Android version, device policy, installer and distribution source can affect whether an APK or sensitive permission is blocked. If installation is blocked, verify the release source and consult [Google Play Protect help](https://support.google.com/android/answer/2812853). Do not bypass a warning for an APK whose source you cannot verify.
4. After installation, turn off **Allow from this source** for the browser or file manager if you enabled it only for this install.

The app can be used without SMS access. See [SMS Entry](sms-entry.md) for what it reads and the separate Android restricted-settings step that some sideloaded installs may show.

## First setup

1. Open **Settings** and select the currency used to display ledger amounts.
2. Open **Accounts** to review the default **Cash** and **Unassigned bank** accounts, or add an account and set its opening balance.
3. Use the add button on **Home** to record an income or expense. A transaction has a title, amount, date and time, type, payment method, account, category and optional notes.
4. Open the side drawer for **Debts & Loans**, **Currency converter**, **Graph View** and other secondary pages. The bottom navigation contains Home, Wallet, Expenses, Savings, Recurring and Accounts.

## Build and developer setup

See [Build from source](building.md). The current `pubspec.yaml` declares Dart SDK `^3.11.0-200.1.beta`; use a Flutter SDK whose bundled Dart satisfies that constraint.
