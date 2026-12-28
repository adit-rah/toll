# Apple setup — founders

Everything here needs the Apple Developer account holder. Nothing in the repo can do it.

## 1. Identifiers

| Identifier | Type | Capabilities |
|---|---|---|
| `com.advan.toll` | App ID | Family Controls, App Groups, HealthKit, In-App Purchase |
| `com.advan.toll.ShieldConfig` | App ID | Family Controls, App Groups |
| `com.advan.toll.ShieldAction` | App ID | Family Controls, App Groups |
| `com.advan.toll.Monitor` | App ID | Family Controls, App Groups |
| `com.advan.toll.Widget` | App ID | App Groups. The target is TollWidgets; the id has no s |
| `com.advan.toll.Report` | App ID | Not built. Keep the id |
| `group.com.advan.toll` | App Group | the App IDs above |

Keep these ids: their Family Controls (Distribution) approvals go with them. No target has Push Notifications, Sign in with Apple or Associated Domains, so invitation links don't open the app. Location, calendar, reminders, microphone, speech, alarms, notifications and the Keychain need no capability. Leave **Data Protection** off on every id: the lock's files are read while the phone is locked. When Xcode Cloud says "Automatic signing cannot update your registered bundle identifier to enable X", tick X on that id, and for App Groups also assign `group.com.advan.toll` under Configure.

If a name must change, change `ios/Config/Base.xcconfig`. A new bundle id needs a new Family Controls (Distribution) request (developer.apple.com/contact/request/family-controls-distribution).

## 2. App Store Connect

- **Paid Apps agreement,** with tax and banking, before anything can be bought, also in TestFlight.
- **In-app purchases,** 13, as in `ios/Shop.storekit`, Family Sharing off. All start `com.advan.toll.`:
  - Non-consumable: `window.lake`, `window.rain`, `window.train`, `window.snow`, `window.wing`, `window.orbit`, `window.every`.
  - Consumable: `gift.lake`, `gift.rain`, `gift.train`, `gift.snow`, `gift.wing`, `gift.orbit`.
  - The earlier app's `com.advan.toll.full` and `com.advan.toll.monthly` aren't sold by this one.
- **App Privacy:** Data Not Collected. It holds while the app has no post office (`PostPlace.now` is nil). Answer again before one is set.
- **Privacy policy URL:** https://dusk.alders.dev/privacy/ (`docs/privacy.md`). Support URL: https://dusk.alders.dev/support/. The app uses `TOLL_SUPPORT_EMAIL` for "writing to us". Nothing in the app reads `TOLL_PRIVACY_URL` or `TOLL_TERMS_URL`, so Settings shows no Privacy or Terms row.
- **Listing and review notes:** `docs/app-store.md`.
- **Age rating:** notes between friends are messaging; nothing typed reaches another person. The app asks people to confirm they're 18 or older, so set 18+ with the override.
- **Regulated medical device:** No.
- **Export compliance:** `ITSAppUsesNonExemptEncryption` is false. Notes to friends are sealed with CryptoKit, which is part of iOS.
- **Name:** under the icon the app says "Toll" (`APP_HOME_NAME`); its pages and permission questions say "Dusk" (`APP_NAME`).

## 3. Toll's services to shut down (outside this repo)

The repo no longer contains the Worker, but deleting the code stopped nothing. Shut down and delete the Cloudflare Worker, D1 database, KV, Queues and R2 at `toll.alders.dev`; the Sentry and TelemetryDeck projects; and revoke the APNs and Sign in with Apple keys. Toll's TestFlight testers' accounts and events live in D1: delete them, and tell testers, before this app ships under the same app record.

## 4. Xcode Cloud

See `ios/README.md`.
