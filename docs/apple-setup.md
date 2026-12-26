# Apple setup — founders

Everything here needs the Apple Developer account holder. Nothing in the repo can do it.

## 1. Identifiers (from Toll, and the widgets')

| Identifier | Type | Capabilities |
|---|---|---|
| `com.advan.toll` | App ID | Family Controls, App Groups, In-App Purchase, HealthKit may stay ticked; the app no longer asks for it |
| `com.advan.toll.ShieldConfig` | App ID | Family Controls, App Groups |
| `com.advan.toll.ShieldAction` | App ID | Family Controls, App Groups |
| `com.advan.toll.Monitor` | App ID | Family Controls, App Groups |
| `com.advan.toll.Widgets` | App ID | App Groups. No Family Controls: the widgets load no lock |
| `com.advan.toll.Report` | App ID | Not built. Keep the id |
| `group.com.advan.toll` | App Group | the six App IDs above |

The pivot keeps these ids so their Family Controls (Distribution) approvals carry over. On `com.advan.toll`, Push Notifications, Sign in with Apple and Associated Domains can be switched off; the app no longer asks for them. Location and the trial date in iCloud Keychain need no capability. Leave **Data Protection** off on every id. It would make the app's files Complete, closed whenever the phone is locked, and Dusk's night runs while it's locked: the monitor starts the lock and records the night from the App Group's files. The default (closed from a restart until the first unlock, encrypted at rest) is what the code expects (`FileContents.unreadable`). When Xcode Cloud says "Automatic signing cannot update your registered bundle identifier to enable X", tick X on that id, and for App Groups also assign `group.com.advan.toll` under Configure.

If a name must change, change `ios/Config/Base.xcconfig`; nothing else hard-codes it. A new bundle id that uses Family Controls needs a new Family Controls (Distribution) request (developer.apple.com/contact/request/family-controls-distribution).

## 2. App Store Connect

- In-app purchases (D163, set up in #299): Lifetime, the non-consumable `com.advan.toll.full`, and Monthly, the auto-renewable `com.advan.toll.monthly` (1 month) in the subscription group "Dusk", with no introductory offer, Family Sharing off for both and Billing Grace Period on. Prices are the founders' to set in App Store Connect; the app shows the App Store's localized prices. Display names and descriptions are in `docs/app-store.md`. The free nights need no product (decisions D7). The Paid Apps agreement, tax and banking must be active for the subscription.
- Agreements: the Paid Apps agreement, with tax and banking, must be active before the in-app purchase can be bought, even in TestFlight's sandbox.
- Privacy label: Data Not Collected (MVP spec §9).
- A privacy policy URL is required (`docs/privacy.md`).
- `TOLL_PRIVACY_URL` (https://dusk.alders.dev/privacy/, where `docs/privacy.md` is published) and `TOLL_SUPPORT_EMAIL` (dusk@alders.dev) are set in `ios/Config/Base.xcconfig`; Settings hides those rows when they are empty. App Store Connect's Support URL is https://dusk.alders.dev/support/ and its Privacy Policy URL https://dusk.alders.dev/privacy/.
- Listing, subtitle and review notes: `docs/app-store.md`, checked against the app after D97 and D98. Paste its quoted notes into App Review Information; no demo account is needed. Each entitlement and Info.plist key has a sentence there, so a new capability needs one before it ships.
- Age rating: answer the questionnaire with no objectionable content, no user-generated content, no web access and no gambling; Dusk has no account and no chat (4+).
- Export compliance: `ITSAppUsesNonExemptEncryption` is false in `ios/Config/App-Info.plist`, so builds skip the question.

## 3. Toll's services to shut down (outside this repo)

The repo no longer contains the Worker, but deleting the code stopped nothing. Shut down and delete the Cloudflare Worker, D1 database, KV, Queues and R2 at `toll.alders.dev`; the Sentry and TelemetryDeck projects; and revoke the APNs and Sign in with Apple keys. Toll's TestFlight testers' accounts and events live in D1: delete them, and tell testers, before the pivot ships under the same app record.

## 4. Xcode Cloud

See `ios/README.md`.
