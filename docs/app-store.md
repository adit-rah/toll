# App Store listing and review notes

Dusk stands for the product name, not chosen yet (spec header). Copy rules from spec §8 apply here too: facts, numbers, no adjectives about the user. Checked against the app as it is after D97 and D98 (#132), after Dawn (D123, #211), after the block screen's "Use a pause" (D127), after Apple Maps was named and the night log left out of backups (D131), after Sleep help and Dawn's no-sound line (D134), after each block's own pauses (D136), after the two ways to pay (D163), and after the Lock Screen widget and the pause's Live Activity (D159). When a screen's words change, change the steps below in the same pull request.

## Listing

- **Subtitle (30):** Lock distracting apps at night *(D170: 30 characters; says what Dusk does. "Your nights, phone-free" promised more than the chosen apps)*
- **Promotional text (170):** Dawn: leave Dusk open on the charger, and the screen stays dark, then brightens before you wake. 7 nights free, then buy it once or monthly. *(D163: 159 characters; Dawn leads, and promotional text can change without a review)*
- **Description:**

  > At night, the apps that keep you up stop opening. Everything else works.
  >
  > • Fit Dusk to your sleep. It can read when you usually fall asleep and wake from Apple Health, or you set the times yourself.
  > • Apps lock 30 minutes before you fall asleep and stay locked 15 minutes after you wake, to start. Each can grow by 15 minutes after a week with few pauses, up to 60 and 30, or stay where you set it.
  > • Pick the apps and sites that keep you up. Everything else stays open. Lock a whole category and keep one app in it open, like a ride or messaging app.
  > • Need a break? A pause opens your night's locked apps for 10 minutes, after a one-minute wait. You get 3 a week, back every Monday at noon, or choose fewer, or none. Other blocks have their own.
  > • Only when you're home, if you like: set home once, and your night starts when you get there.
  > • On the Lock Screen, if you like: a widget says when apps lock and open again, and a pause shows when apps open and lock again, counting down to the lock.
  > • In the minutes before sleep, or lying awake later, three things to do with the phone down: tomorrow's list on paper, slow breathing with a soft tone or, without sound, a slow pulse you feel, or a word game for bed.
  > • Dawn, if you like: start it at night and leave Dusk open on the charger. The screen stays black, then brightens from deep red to warm white over the 30 minutes before you wake. It makes no sound, so keep your alarm set. Not on iPhone 11 or SE, whose screens can't go fully dark.
  > • Each morning, last night in plain facts. Each night the apps stayed locked adds a star to your sky.
  >
  > 7 nights free, with nothing charged when they end. Then Lifetime, bought once, or Monthly, which renews each month until you cancel. Without Lifetime or Monthly, nothing is locked. No account.
  >
  > Monthly is charged to your Apple Account and renews automatically each month at the price shown in the App Store until you cancel it. Cancel at least a day before it renews, in Settings › Apple Account › Subscriptions. Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/ · Privacy Policy: https://dusk.alders.dev/privacy/
  >
  > No servers. We never see your data. When you set a place, the map and your search come from Apple Maps.
  >
  > Dusk isn't a treatment for insomnia or any other sleep disorder. If trouble sleeping keeps coming back, talk to a doctor.

- **Keywords (100):** sleep,bedtime,night,screen time,app blocker,focus,limit,block apps,wind down,routine,sunrise,dawn *(#211: "phone" made way for Dawn; the subtitle has it)*
- **Category:** Health & Fitness (secondary: Productivity)
- **Age rating:** 4+
- **Privacy label:** Data Not Collected. The trial start date and the night ledger in iCloud Keychain (decisions D78, D143) don't change it: Apple holds them end-to-end encrypted on the person's behalf, and the developer never receives them. The ledger holds only Dusk's own facts about each night (whether the lock ran, its times and minutes, reaches and pauses), nothing from Apple Health, so no health information goes to iCloud (guideline 5.1.3); the person can erase it from Settings (D147). Sleep read from Apple Health (#144) doesn't change it either: it stays on the device. Nor does Dawn (D123): the battery level, charging state, thermal state and model identifier are read on the phone and never sent. Your sky's image goes only where the person sends it with the share sheet. Apple Maps doesn't change it (D131): the map's tiles and the words typed to search for a place go to Apple's own service to answer that request, and neither the developer nor any partner of the developer receives them, so in App Store Connect's sense nothing is collected. The privacy manifests (`PrivacyInfo.xcprivacy` in each target's folder) say the same: no tracking, no collected data.
- **Prices** are named only in App Store Connect, never in the listing's words or the app's: the App Store shows each in-app purchase's price beside the listing, and the app shows StoreKit's (`displayPrice`, and Monthly's `subscriptionPeriod`). A new price or a sale there needs no update here or in the app (D34, D163).
- **In-app purchases (D163):**
  - `com.advan.toll.full`, non-consumable. Display name "Lifetime". Description: "Keeps apps locking every night after the free nights, for good." Family Sharing off.
  - `com.advan.toll.monthly`, auto-renewable, 1 month, the only product in the subscription group "Dusk". Display name "Monthly". Description: "Keeps apps locking every night after the free nights, renewing each month until cancelled." No introductory offer or free trial; Family Sharing off; Billing Grace Period on.
- **Subscription disclosure (guideline 3.1.2):** in the app, beside the Subscribe button, the name, price, length and that it renews until cancelled, and under the choice the full terms with Terms of Use and Privacy Policy links (`Copy.Purchase.terms`, D163); on setup's deal, the same choice and terms right above Start my 7 free nights and the chosen option's own button, Subscribe or Buy Lifetime (D165); in the listing, the description's second-last paragraph above, with both links. In App Store Connect, the Terms of Use (EULA) link goes in the description, as above, or the License Agreement field, and the Privacy Policy URL in App Privacy (#299).

## Review notes

Paste everything in the quote into App Store Connect's notes, without the bold. No sign-in is needed. *(#213: 3,591 characters as pasted after D131, D136, D137, D141, D146, D153, D159, D163 and D165, newlines included, of the field's 4,000, counted on the quote's text without its `> ` and bold markers. Keep it at 3,600 or fewer; what the reviewer can see in the app stays out.)*

> Dusk is a personal self-control tool for sleep. A person locks the apps they choose on their own iPhone at night and at other hours they set, with Screen Time's individual authorization. No parental or remote control, account, server or data collected. Beyond StoreKit, its only requests are MapKit's tiles and place search.
>
> **To see a block (about 3 minutes):**
> 1. On a fresh install: "Get started", "Start my 7 free nights".
> 2. "Set my hours myself".
> 3. Fall asleep in about 20 minutes, wake a few hours later. Continue.
> 4. Leave the recommended 30 minutes before sleep, so apps lock at once. Continue.
> 5. "Allow Screen Time": Allow, Continue on Apple's sheet, Continue.
> 6. "Choose apps", pick any app, Done, Continue.
> 7. "Is this home?": answer the location prompt, then Skip.
> 8. Ready says "From now until …". Done.
> 9. Open that app: "Locked until …", with "Never mind" and "Use a pause", which opens Dusk's pause: 10 minutes after a 60-second wait, 3 a week by default. Nothing else ends a night early: "Turn Dusk off" (Settings) waits until nothing is locked.
>
> **Purchase (3.1.1, 3.1.2, 4.10).** 7 free nights, no payment details or charge; then Lifetime (com.advan.toll.full, once) or Monthly (com.advan.toll.monthly, renewing), or nothing locks. It pays for Dusk's features, not Screen Time. Test: step 1's "Subscribe", or Settings' "Keep Dusk" then "Subscribe" or "Buy Lifetime". Settings: "Manage subscription", "Restore purchase". A reinstall keeps the free nights (Keychain). Background fetch only re-reads StoreKit.
>
> **Family Controls.** Individual authorization (.individual). Five extensions: a DeviceActivity monitor starts and ends nights with the app closed; a shield configuration and shield action draw the block screen and handle its buttons; a DeviceActivity report shows screen time after bed in the app, which never receives the number; a widget extension shows a Lock Screen widget and a pause's Live Activity, no push. All share one on-device file (App Group).
>
> **Location (5.1.1, 5.1.5, 2.5.4).** Optional; never at launch. Setup's "Is this home?" asks for While Using; Skip goes on. Always comes later: Tonight once home is set, or Settings › "Only when I'm home". With Always, nights follow arriving and leaving home, app closed. Only the home point is stored; otherwise nights keep set times.
>
> **HealthKit (2.5.1, 5.1.1, 5.1.3).** Optional, read-only: Sleep Analysis, after "Use Apple Health" on "Fit Dusk to your sleep", to suggest hours and show past nights. Nothing is written to Health or leaves the phone.
>
> **Background audio (2.5.4).** An optional breathing tone, playing with the screen locked, 1 to 10 minutes. To hear it after step 9, before sleep: Tonight › "Before sleep" › "Breathe for 3 minutes".
>
> **Dawn (brightness, Auto-Lock).** Optional, started nightly: on in Settings › Dawn, then "Start dawn" on Tonight, then "Start". In front, Dusk keeps the screen awake (isIdleTimerDisabled) and sets its brightness: lowest, then rising over the 30 minutes before wake. A 3-second hold leaves; when Dusk leaves the front, iOS takes both back. It reads battery level, charging and thermal state (stops at 20% unplugged or critically hot) and the model identifier (not offered on iPhone 11 or SE), on the device. To see it: Settings › Dawn › "See it".
>
> **Notifications.** Local only, never at launch, each opt-in: "Apps lock in 20 min" before each night (Settings › Heads-up), with Dawn on, a reminder at bed (Settings › Dawn › "Remind me at bed"), and once, when nights Dusk is off start using free nights.
>
> **Encryption.** None beyond the system's (ITSAppUsesNonExemptEncryption is false).

## Capabilities and where the notes cover them

Every entitlement and Info.plist key in `ios/Config/` has a sentence above, in the notes themselves: nothing is left to an attachment (#213). A change to either file changes this table and the notes.

| Capability | Where it's declared | Notes paragraph |
|---|---|---|
| Family Controls | `App.entitlements`, `Extension.entitlements` (`com.apple.developer.family-controls`) | Family Controls |
| App Groups | every entitlements file, `TollAppGroup` in every Info.plist | Family Controls |
| HealthKit, read only | `App.entitlements` (`com.apple.developer.healthkit`), `NSHealthShareUsageDescription`, `NSHealthUpdateUsageDescription` (nothing is written) | HealthKit |
| Location, While Using and Always | `NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription` | Location |
| Background audio | `UIBackgroundModes` `audio` | Background audio |
| Background app refresh (D163: re-reads StoreKit so a renewal reaches the state with Dusk unopened) | `UIBackgroundModes` `fetch`, `BGTaskSchedulerPermittedIdentifiers` (`com.advan.toll.store-refresh`) | Purchase |
| Export compliance | `ITSAppUsesNonExemptEncryption` false | Encryption |
| In-App Purchase | App ID capability; no entitlement key | Purchase |
| Keychain and iCloud Keychain (the free nights' start; the night ledger, D143) | none needed (the app's own access group) | Purchase |
| Local notifications | none needed | Notifications |
| Screen brightness and Auto-Lock (Dawn) | none needed (`UIScreen.brightness`, `isIdleTimerDisabled`) | Dawn |
| Four of the five extensions | `NSExtension` in `Monitor-`, `ShieldAction-`, `ShieldConfig-`, `Report-Info.plist` | Family Controls |
| The widget extension (D159): a Lock Screen widget and the pause's Live Activity, no push | `NSExtension` (`com.apple.widgetkit-extension`) in `Widgets-Info.plist`; `Widgets.entitlements` (App Groups only); `NSSupportsLiveActivities` in `App-Info.plist` | Family Controls |
| Privacy manifests: UserDefaults (CA92.1, the app's own), boot time (35F9.1: a block's time is measured from the last boot, so a clock change can't move it, D12), no tracking, no data collected | `PrivacyInfo.xcprivacy` in `App/`, `Monitor/`, `ShieldAction/`, `ShieldConfig/`, `Report/`, `Widgets/`; CI checks each bundle has one | None: App Store Connect reads them at upload (D131) |
