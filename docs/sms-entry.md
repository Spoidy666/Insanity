# SMS Entry

SMS Entry is implemented for Android. It processes supported incoming payment SMS alerts; it does not read bank-app notifications, statements or a backlog of old SMS. The Android broadcast receiver and parser are in `android/app/src/main/java/com/example/spring_autumn/`, with settings, review and history UI under `lib/Settings/` and persistence in `lib/Database/sms_store.dart`.

## Modes

| Mode | Current behavior |
| --- | --- |
| Disabled | Stops SMS detection in the app. Android's SMS permission may remain granted until revoked in Android settings. |
| Assisted | Stores detections for the user to review before they affect the ledger. |
| Automatic | Posts a detected transaction only if parsing and the checks described below pass. Anything uncertain stays in Pending review. |

Automatic does not mean every detected text is posted. The receiver can require review for an unknown/unlinked account, currency mismatch, missing payment reference or method, uncertain payment direction, delayed message, suspicious sender, duplicate or possible transfer/reversal, matching recurring schedule, insufficient available funds, or a merchant marked for review. A detected transaction appearing in Pending review can therefore be the expected safety behavior even in Automatic mode. The page lists a reason for review where available.

## What the parser records

The Android parser recognizes supported debit, credit and UPI/payment message patterns, extracts fields such as amount, currency, sender/account suffix, time, reference, payment method and payee/merchant when present, and uses a title/category suggestion. Exact extraction depends on the SMS format. It is not guaranteed to understand every bank, issuer or wording. Merchant mappings can set a preferred title and category for detected merchant names or aliases. Account identification links sender IDs and account suffixes to an app account; it is distinct from merchant mapping.

Automatic entries use the received SMS timestamp as the transaction timestamp when posted. The app checks for duplicates and possible same-reference transfers/reversals; equal amounts alone are not sufficient to establish a duplicate. Review lets the user inspect and edit a pending entry, match supported transfers, approve it, or reject it. The SMS page also separates pending, automatically recorded, approved, matched-transfer and rejected history.

## Notes and history

Transaction notes can be **Condensed**, **Full SMS** or **No notes**. Full SMS notes may contain account/balance details and can appear in a transaction export. Processed SMS history and pending records are stored in the local app database. The page shows an estimated history size and supports deleting history entries or clearing processed history. Deleting an SMS history record is not the same as deleting a transaction already in the ledger.

## Android permission and safety

Android's `RECEIVE_SMS` permission is sensitive. Granting it can expose incoming SMS, which may include personal conversations and verification codes. Insanity's documented behavior filters incoming messages on-device and discards unrelated messages; it does not scan app notifications, statements or old inbox messages. The receiver is enabled by the app when SMS Entry is enabled and the permission is granted.

Some Android versions may show **Restricted settings** for an app installed from an APK. Allowing restricted settings and granting the SMS permission are separate steps, and menus or enforcement can vary by device and installer. Follow the prompt only if you trust the app and the exact APK source. Stop if someone unexpectedly pressures you to change security settings or asks for a verification code or PIN. Do not pause Google Play Protect to get around an unclear warning. If you do not want to grant SMS access, leave SMS Entry disabled and enter transactions manually.

To revoke access, open Android **Settings > Apps > Insanity > Permissions > SMS** and choose **Don't allow** (wording may vary). Previously saved transaction and history data remain until removed in the app or its data is cleared.

## Known limitations

- Parser coverage is format-dependent; a message can be detected but left for review when a required field is absent or ambiguous.
- Sender names and message content can be spoofed. Automatic mode should be used only with senders/accounts the user has deliberately linked and trusts.
- Merchant/category suggestions are not guaranteed to be correct. Review uncertain detections and check ledger balances after enabling Automatic mode.
- SMS delivery and broadcast processing depend on Android, device state and permission behavior. The implementation does not claim that every message will be received or posted immediately.
