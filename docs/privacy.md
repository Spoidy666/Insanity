# Privacy and data

These notes describe data handling visible in the current repository. They are not a guarantee about Android backups, device access, exported files or future versions.

## On-device storage

The app opens a SQLite database named `transaction.db` through `sqflite`. It stores transaction records, accounts, transfers, savings, recurring schedules, loan data and SMS detection/review history. The app also uses Android/shared preferences for settings such as theme, currency, profile fields, SMS options and converter preferences. Profile image paths are saved in preferences; the selected image is stored as a device file. The source does not configure an Insanity account service or cloud synchronization for this data.

Uninstalling or clearing app data can remove app-private records. Export data you need to keep before uninstalling. CSV files created or shared by the user can leave the app's private storage and may be handled by the selected file provider or receiving app.

## SMS

If the user grants SMS permission and enables SMS Entry, the Android receiver processes incoming messages for supported payment formats. The app documents on-device filtering and discarding unrelated messages, and does not scan old messages, bank-app notifications or statements. Parsed entries and retained SMS history are stored locally. Full SMS notes can include sensitive details such as balances and may be included in transaction exports. See [SMS Entry](sms-entry.md) for modes, review checks, permission steps and limits.

## Exchange-rate requests

Internet access for exchange rates is disabled by default and controlled separately in **Settings > Security**. If allowed, the converter requests a public USD-based rate table from `api.frankfurter.dev` over HTTPS while the converter is visible and the app is resumed. It refreshes when no saved table is available or its saved data is at least 24 hours old. It caches the table on-device. The request does not include the user's amount, selected currency pair, transactions, account details or SMS; the rate provider can still observe the request and the device's IP address.

Disabling this app setting stops rate requests. Saved rates remain available offline. The switch controls this app's requests and does not change Android's system-level network permission.

## Permissions and third-party dependencies

The Android manifest declares SMS receive, Internet, boot-receive and notification permissions. SMS is optional; Internet access is used by the converter only after its in-app setting is enabled. Reminder delivery depends on Android scheduling and notification behavior. The project uses third-party Flutter packages listed in [`pubspec.yaml`](../pubspec.yaml); consult their documentation and Android behavior when assessing a particular build.
