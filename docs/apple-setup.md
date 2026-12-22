# Apple setup — founders

Everything here needs the Apple Developer account holder. Nothing in the repo can do it.

## 1. Identifiers (unchanged from Toll)

| Identifier | Type | Capabilities |
|---|---|---|
| `com.advan.toll` | App ID | Family Controls, App Groups, In-App Purchase, HealthKit (D97; not Clinical Health Records, not Background Delivery) |
| `com.advan.toll.ShieldConfig` | App ID | Family Controls, App Groups |
| `com.advan.toll.ShieldAction` | App ID | Family Controls, App Groups |
| `com.advan.toll.Monitor` | App ID | Family Controls, App Groups |
| `com.advan.toll.Report` | App ID | Family Controls, App Groups (#65: Apple's screen time after bed, the `TollReport` extension) |
| `com.advan.toll.Widgets` | App ID | App Groups only (D159: the Lock Screen widget and the pause's Live Activity, the `TollWidgets` extension). New: register it before a build with `TollWidgets` reaches `main`, or Xcode Cloud can't sign any release. No Family Controls, so no Distribution request |
| `group.com.advan.toll` | App Group | the six App IDs above |

The pivot keeps these ids so their Family Controls (Distribution) approvals carry over. On `com.advan.toll`, Push Notifications, Sign in with Apple and Associated Domains can be switched off; the app no longer asks for them. `com.advan.toll.Report` is built again since #65 (it was Toll's, so its Family Controls (Distribution) approval should carry over): before a build with `TollReport` reaches `main`, check in the developer account that the id still has Family Controls with the Distribution approval, and tick App Groups with `group.com.advan.toll`, or Xcode Cloud can't sign it. Location needs no capability, only the purpose strings in `ios/Config/App-Info.plist`; nor do the breathing tone before sleep (the audio background mode is an Info.plist key), the trial date in iCloud Keychain, or the heads-up (a local notification, so Push Notifications stays off). HealthKit must be ticked on `com.advan.toll` before a build with `com.apple.developer.healthkit` reaches `main`, or Xcode Cloud can't sign it. With HealthKit, App Store Connect's upload check wants both `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription` in `App-Info.plist`, even though Dusk only reads (ITMS-90683); the update string says so. Leave **Data Protection** off on every id. It would make the app's files Complete, closed whenever the phone is locked, and Dusk's night runs while it's locked: the monitor starts the lock and records the night from the App Group's files. The default (closed from a restart until the first unlock, encrypted at rest) is what the code expects (`FileContents.unreadable`). When Xcode Cloud says "Automatic signing cannot update your registered bundle identifier to enable X", tick X on that id, and for App Groups also assign `group.com.advan.toll` under Configure.

If a name must change, change `ios/Config/Base.xcconfig`; nothing else hard-codes it. A new bundle id needs a new Family Controls (Distribution) request (developer.apple.com/contact/request/family-controls-distribution).

## 2. App Store Connect

- In-app purchases (D163, set up in #299): Lifetime, the non-consumable `com.advan.toll.full`, and Monthly, the auto-renewable `com.advan.toll.monthly` (1 month) in the subscription group "Dusk", with no introductory offer, Family Sharing off for both and Billing Grace Period on. Prices are the founders' to set in App Store Connect; the app shows the App Store's localized prices. Display names and descriptions are in `docs/app-store.md`. The free nights need no product (decisions D7). The Paid Apps agreement, tax and banking must be active for the subscription.
- Agreements: the Paid Apps agreement, with tax and banking, must be active before the in-app purchase can be bought, even in TestFlight's sandbox.
- Privacy label: Data Not Collected (MVP spec §9). Reading Health on the device doesn't change it (`docs/app-store.md`).
- A privacy policy URL is required, and with HealthKit the policy must say what Health data is read and that it stays on the device (`docs/privacy.md`).
- `TOLL_PRIVACY_URL` (https://dusk.alders.dev/privacy/, where `docs/privacy.md` is published) and `TOLL_SUPPORT_EMAIL` (dusk@alders.dev) are set in `ios/Config/Base.xcconfig`; Settings hides those rows when they are empty. App Store Connect's Support URL is https://dusk.alders.dev/support/ and its Privacy Policy URL https://dusk.alders.dev/privacy/.
- Listing, subtitle and review notes: `docs/app-store.md`, checked against the app after D97 and D98. Paste its quoted notes into App Review Information; no demo account is needed. Each entitlement and Info.plist key has a sentence there, so a new capability needs one before it ships.
- Age rating: answer the questionnaire with no objectionable content, no user-generated content, no web access and no gambling; Dusk has no account and no chat (4+).
- Export compliance: `ITSAppUsesNonExemptEncryption` is false in `ios/Config/App-Info.plist`, so builds skip the question.

## 3. Toll's services to shut down (outside this repo)

The repo no longer contains the Worker, but deleting the code stopped nothing. Shut down and delete the Cloudflare Worker, D1 database, KV, Queues and R2 at `toll.alders.dev`; the Sentry and TelemetryDeck projects; and revoke the APNs and Sign in with Apple keys. Toll's TestFlight testers' accounts and events live in D1: delete them, and tell testers, before the pivot ships under the same app record.

## 4. Xcode Cloud

See `ios/README.md`.
