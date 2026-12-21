## Insanity

Insanity is a personal finance app for Android. Track spending across accounts, set savings goals, manage recurring payments, and see what you owe or expect to get back. You can enter transactions manually or let Insanity suggest entries from incoming bank SMS alerts.
Getting started
Install the Android APK
1. Open GitHub Releases and download the .apk under Assets if one is available. The source code ZIP is for developers.
2. Open the APK. If Android asks for permission to install unknown apps, tap Settings and enable Allow from this source for the browser or file manager you used.
3. Return to the installer, let Google Play Protect scan the APK if prompted, and tap Install if the checks pass.
4. After installation, go to Settings → Apps → Special app access → Install unknown apps. Select the same browser or file manager and turn Allow from this source off.
If Google Play Protect blocks installation
Insanity declares RECEIVE_SMS for optional transaction detection. On some devices, Google Play Protect may block an APK downloaded outside Google Play because it requests this sensitive permission. This can happen before you open the app, even if you plan to use manual entry.
[!IMPORTANT]
Pausing Play Protect is not a standard installation requirement. Keep it enabled. If you already paused it, turn scanning back on in Play Store → Profile → Play Protect → Settings. If installation is blocked, check the release source and report the exact warning, Android version, and device model in Issues. Remove any personal or banking details from screenshots.

Set up your first transaction
1. Choose your currency in Settings.
2. Open Accounts and add the account you use most, including its opening balance.
3. Tap + on Home to record income or an expense. Use the filters beside the date to narrow the list by category or payment method.
Optional SMS entry
Open Settings → SMS Entry and start with Assisted mode to review detected transactions before saving them. Link your bank account and check a few entries before switching to Automatic. Uncertain matches still go to review.

If Android restricts SMS access after installation, see Android’s restricted settings guide. Only grant access if you trust the build. You can leave SMS Entry off and continue recording transactions manually.

## Documentation

- [Features and user guide](docs/features.md)
- [Debts and loans](docs/debts-and-loans.md)
- [Privacy and data](docs/privacy.md)
- [Architecture and storage](docs/architecture.md)
- [Build from source](docs/building.md)

## Acknowledgements

Parts of Insanity's UI and design language were inspired by [Namida](https://github.com/namidaco/namida), a beautifully designed music and video player.

A special thanks to Namida's developer for creating such an inspiring application. If you haven't already, go check it out and consider giving the project a star! ⭐