# Sleep pivot — MVP spec

Date: 2026-11-17 · Companion: `sleep-pivot-brief.md` (why and for whom). This document is what gets built. `[Name]` stands for the product name, not yet chosen. Numbers marked *(config)* are starting values in one config file and are expected to change.

**Kickoff line for the builder:** "Read `docs/sleep-pivot-brief.md`, then build `docs/sleep-pivot-mvp.md` in the existing Toll repo, in the order of §12. Read the existing code first. Stop and ask at the points listed in §13."

## 1. The product

When the user is at home inside their sleep window, everything on the phone is blocked except what they chose to keep open. One scarce door lets one app through for a few minutes. Seven nights are free; after that a single purchase keeps it running (amended by D163: Lifetime, bought once, or Monthly, a subscription). Everything lives on the device.

## 2. Scope

**In:** setup; the nightly block; the door; trial and one-time purchase (and, by D163, a monthly subscription beside it); a status screen; settings; a transition log (kept until the founders remove it).

**Out:** accounts, backend, any networking beyond StoreKit; friends, school, invites, profiles; insights, charts, share cards; notifications other than the block-screen route on older iOS; multiple places or schedules; a way to end the whole night; widgets; Android. (Amended: one heads-up, D68, and Dawn's reminder, D123; Dawn is a screen inside the app, not a widget. Two Lock Screen surfaces, D159: a widget that says when apps lock and open, and a pause's Live Activity; no other widget.) Delete the corresponding Toll code; do not flag it off.

## 3. Terms

| Term | Meaning |
|---|---|
| **Sleep window** | Start and end time, local, repeating nightly. May cross midnight. |
| **Home** | One circular region around a point the user confirms. Radius 150 m *(config)*. |
| **Block** | The shield on everything except the user's keep-open list. On only when home AND inside the window AND entitled (trial or purchased). |
| **Keep-open list** | Apps and sites the user exempts from the block. |
| **Door** | The one way through: one chosen app, a few minutes, after a wait. |
| **Unlock** | One use of the door. A small supply. |
| **Night** | One sleep window, counted when it ends. |
| **Dawn** | Dusk left open on the charger at night: the screen stays dark, then brightens over the minutes before the night ends (D123). |

## 4. Rules

**Block**
- B-1. Block is on if and only if: home, inside the window, and entitled.
- B-2. Arriving home inside the window turns it on. Leaving home turns it off. The window ending turns it off.
- B-3. Edits to the window, home or the keep-open list made while the block is on take effect when it next turns off. Outside a block they apply at once.
- B-4. If state is uncertain after the window's end time (missed callback, restart, clock change), the block is lifted. It must never be stuck on in the morning.
- B-5. On every app launch, foreground and extension wake, reconcile: compute what the block should be from the clock, the last known home state and entitlement, and apply it.
- B-6. Every transition is appended to the log with time, cause and resulting state.

**Door**
- D-1. From the block screen the user opens `[Name]`, picks one blocked app, and waits 90 s *(config)*. Leaving the app does not cancel the wait; the end time is stored.
- D-2. When the wait ends the chosen app is unblocked for 5 minutes of use *(config)*, then blocked again. If the timing callback is missed, re-block on the next reconcile after the stored expiry.
- D-3. Opening the door spends one unlock at the moment the app is unblocked, not when the wait starts. Cancelling during the wait costs nothing.
- D-4. Regret: if the user taps "Lock again" within 2 minutes *(config)* of the app being unblocked, the unlock is returned. The app says this on the door-open screen. It is not mentioned anywhere else.
- D-5. Supply: 3 unlocks *(config)*, shown wherever the door is offered. At 0 the door is not offered and the screen says when one returns. (Amended by D67 and D136: each block has its own pauses. The night has 3 a week unless the person changes it in its block editor, 0 to 7 *(config)*; another block also sets its own wait and minutes from the config's choices, starting at the night's. A block set to 0 offers no pause anywhere, and its block screen says "No pauses for this block.")
- D-6. Refill: one unlock returns after 7 consecutive nights *(config)* in which none was spent, up to the maximum. There is no other way to get one. (Amended by D67 and D136: each block's pauses come back to its own count at noon on Monday, none carried over. A day block's pause never counts toward the night's buffer week.)
- D-7. One door at a time. There is no way to end the block for the night. (Amended by D136: one pause at a time across every block; a pause lifts only its own block's shield, so another block that's on stays locked.)

**Trial and purchase**
- P-1. Setup's deal, the screen after Dusk's first (D165), and the store listing state the terms before the free nights start: 7 nights free, then Lifetime once or Monthly, and nothing is charged when the free nights end. Prices on screen are the App Store's (`displayPrice`, and Monthly's `subscriptionPeriod`), never written in the app; until StoreKit answers, the words say "one purchase" and "monthly" (amended by D78, D34, D163 and D165, and back to 7 nights on 2026-11-30; the words are in `Copy`). Wherever Monthly is offered, its terms are beside the button: its price, its length, that it renews until cancelled, how to cancel, and the Terms of Use and Privacy Policy (App Store guideline 3.1.2, D163).
- P-2. The trial covers the first 7 nights *(config)* after setup, whether or not the user was home (D78's 14, back to 7 in D121).
- P-3. After the trial, without a purchase or Monthly, the block does not turn on. The status screen shows the week's summary and the choice of the two (amended by D163; Off says why and has one way on: the choice, Manage subscription in billing retry, or Check again when Dusk couldn't check Monthly).
- P-4. Two ways to pay (amended by D163): Lifetime, one non-consumable purchase (`com.advan.toll.full`), and Monthly, an auto-renewable subscription (`com.advan.toll.monthly`, group "Dusk"), with no App Store trial or introductory offer and Family Sharing off. Entitled is Lifetime bought and not revoked, or Monthly active or in Apple's billing grace; the app keeps Monthly's latest end, and past it nights keep locking for `subscription.checkGraceDays` while Dusk can't check, so a paying subscriber is never switched off on an old copy. Restore is available in Settings and on the purchase screen; Manage subscription in Settings while subscribed. Trial start is stored where a reinstall does not reset it.
- P-5. No price, feature or reminder varies by user. No prompts to buy before the trial ends, other than a quiet "night 5 of 7" line on the status screen.

## 5. Platform facts and unknowns

Known from the Toll work: tokens are opaque (the app cannot tell which app is which); DeviceActivity intervals must be at least 15 minutes and callbacks can be late or missing; the monitor extension has a small memory ceiling and no network; more than 50 individually shielded tokens fails; on iOS 26.5+ the block screen can open the app directly, below that it needs a notification the user taps.

Consequences for this product:
- **The block uses "everything except" shielding** (all categories, with the keep-open list as exceptions), not a list of chosen apps.
- **The app cannot preselect the keep-open list,** because it cannot identify Maps or Music. Setup opens the system picker with a line suggesting what to keep (messages, maps, music, ride-hailing, the clock). Whatever the user picks is the list.
- **The door's 5 minutes** is a usage threshold inside a 15-minute interval, with a stored expiry as the fallback.

**To verify on a device before relying on it** (report findings in `docs/decisions.md`):
1. Phone calls, alarms and Emergency SOS work during an "everything except" block without being on the keep-open list.
2. Whether Messages is blocked by default and needs to be on the list.
3. Region enter and exit wake the closed app within two minutes; behaviour after restart, force-quit, Low Power Mode, airplane mode.
4. The monitor extension can read a shared home flag at window start.
5. Which location authorization is required, and the exact prompts the user sees.
6. Apple's current rule for a free trial on a non-subscription purchase, and for background location in this category.

## 6. Mechanism (suggested, to be confirmed by §5)

- A repeating DeviceActivity schedule for the sleep window. On start: if entitled and the shared home flag is true, apply the shield. On end: clear it.
- Region monitoring for home. On enter: set the flag; if inside the window and entitled, apply the shield. On exit: clear the flag and the shield.
- A separate short DeviceActivity activity per door use, with a usage threshold; on threshold or interval end, re-apply the shield for that app.
- State in the App Group: window, home flag and timestamp, entitlement, door state with expiries, unlock supply and refill counter, trial start.
- `reconcile()` in shared code, called from the app and every extension entry point.

## 7. Screens

Plain words, facts only, no encouragement. Titles sit at one position on every screen. Light and dark. Visual foundations and motion rules carry over from `toll-design.md` §2.

**Setup (shown once)**
1. **Welcome.** `[Name]`. "7 nights free. Then $24.99 once, or $4.99 a month." ("Then one purchase, or monthly." until StoreKit gives the prices; D163.) Button: "Start my 7 free nights" (D78, D34, D97; 7 nights from D121).
2. **Wake time.** "When do you get up?" A time picker. Beneath: "Your nights: 10:30 pm to 7:00 am" (wake time minus 8 h 30 min *(config)*), editable. Button: "Continue".
3. **Home.** "Where do you sleep?" A map centred on the current location with the region drawn. Button: "This is home". Precedes the location prompt with one line: "`[Name]` only checks whether you are home. It never records where you go."
4. **Permissions.** "`[Name]` needs two things": Screen Time, Location. One button, "Allow", runs the system prompts. If denied: the row says so, one line explains, the button becomes "Try again". There is no skip.
5. **Keep open.** "What should still work at night?" One line: "Most people keep messages, maps, music and the clock." Button: "Choose" opens the system picker. On return the chosen items are listed. Button: "Done".
6. **Ready.** "Tonight at 10:30 pm, if you're home." Button: "OK".
- (Amended by #144, D133 and D152: seven steps, each one idea, a title that says it and at most one short sentence. **Welcome:** "Apps lock at night, so you can sleep." "You choose the apps and the hours." The deal: "7 nights free" "Then $24.99 once, or $4.99 a month."; used: "Free nights used" "Ended Nov 14. $24.99 once, or $4.99 a month." (both by D163); bought: "Purchased" (or "Subscribed") "Purchase complete." **Fit Dusk to your sleep:** "Your sleep in Apple Health suggests your hours, and stays on this iPhone." Buttons "Use Apple Health", "Set my hours myself". **Your sleep:** found, "You usually sleep 11:20 pm – 7:10 am" and "From your last 28 nights in Apple Health."; asked, "When do you sleep?" and "Your best guess is fine.", or after Health had too few, "Apple Health has too few recent nights, so your best guess is fine." **Apps lock around your sleep:** "Recommended to start, and you can change either." Each side's sheet: "Apps lock this long before you fall asleep, and longer after a week with few pauses." / "Apps stay locked this long after you wake, and longer after a week with few pauses." **Allow Screen Time:** "Dusk can't see which apps you use, or for how long."; the row "To lock apps at night"; refused, "Try again, or turn it on in Settings › Screen Time." **What keeps you up?:** "Leave out anything you need at night, like maps, rides or an authenticator." **Ready:** "You're set" "Apps lock at 10:50 pm tonight.", the night as Lock, Sleep and Open, and "Free until the morning of Dec 21, then $24.99 once, or $4.99 a month." or, with the free nights used, "Nothing is locked until you buy Dusk or subscribe." (both by D163))
- (Amended by D156: Welcome stands on Tonight's evening sky with Horizon, the app icon's art, in place of the moon-and-lock tile; Ready stands on the sky Tonight opens with, the night drawn across it, with no card of Lock, Sleep and Open: the picture says them, and at accessibility sizes they are lines under it. Done goes into Tonight on the same sky, at once. The words are unchanged.)
- (Amended by D153: between the apps and Ready, **Is this home?**: "Dusk keeps only this spot, and only on this iPhone." The map with home where the phone is (iOS's While Using prompt as the step opens), "Your current location" with Move, Small · Medium · Large; "Yes, this is home", "Skip", "Not home right now". With location off: "Location is off, so apps lock at your set times wherever you are." and Continue. Always is asked later, from Tonight's location note, "Choose Always". This amends step 3's place in the order and step 4: setup asks for While Using alone.)
- (Amended by D165: Welcome becomes two screens. **Dusk:** Horizon with the name beside it, then the promise on the evening sky, as above, and one button, "Get started", or "Continue" for someone coming back (setup progress kept, free nights started on this phone or Apple ID, or Lifetime or Monthly found). **The deal**, after it: "Dusk is paid"; "Your first 7 nights are free." over seven empty segments; "When they end, nothing is charged and Dusk turns off until you choose."; the two options at StoreKit's prices, Monthly first and chosen (D164); the subscription's terms with Terms of Use and Privacy Policy; "Start my 7 free nights", then "Subscribe" (or "Buy Lifetime", by the option chosen) and "Restore purchase". With the free nights used: "Your free nights are used." "Nothing is locked until you buy Dusk or subscribe." and "Set up Dusk". Free nights running and anyone paid go from Dusk straight to Fit Dusk to your sleep; kept progress to its step. Welcome's deal card and "Buy it now" are gone.)

**Status (the only main screen)**
- Top: state in one line. "Locked until 7:00 am" / "Starts at 10:30 pm, if you're home" / "You're away. Nothing is locked." ("locked" is the state's one word, D137.) Before the night, under the time: "At home · apps open at 7:15 am", "Once you're home · …" or "Anywhere · …" (D140).
- Beneath: "Unlocks left: 2 of 3". If below the maximum: "One returns after 4 more nights without using any."
- During the trial: "Night 5 of 7 free.", every free night; while anything is locked it's a label, not a way to buy (D137).
- A gear for Settings. Nothing else.

**Block screen (system-rendered)**
- Title: "Locked until 7:00 am". Subtitle: why, then the pauses: "This app is locked for the night. 3 of 3 pauses left this week." Another block: "This app is locked during Study." A website: "This site is locked …". None left: "No pauses left. They come back Monday."
- When it can't tell which block is on: "Locked" and "This app is locked." When it can't read the state at all, the pauses are left out too.
- Buttons: "Never mind" · "Use a pause", which opens `[Name]` at the pause; none left, no second button.
- An app more than one block that's on locks: "Locked until" the last one's end, "Study and your night both lock this app, so a pause can't open it.", no second button.
- (Amended by D32, D67, D84, D127, D137 and D142.)

**Door (sheet over Status, opened from the block screen)**
- Choosing: "Open one app for 5 minutes?" "Unlocks left: 2 of 3." Button: "Choose app" → system picker limited to one. Quiet: "Not now".
- Waiting: the app's icon, a countdown, "Opens in 1:30." Quiet: "Cancel". One line: "Cancelling costs nothing."
- Open: "Open for 5 minutes of use." Button: "Lock again". For the first 2 minutes, one line: "Lock again in the next 2 minutes and you keep the unlock."
- None left: "No unlocks left. One returns after 7 nights without using any."

**Trial ended (replaces Status until purchase)**
- "Seven nights." Then facts from the log: nights blocked at home, times the block screen came up, unlocks used.
- Button: "Keep Dusk — $24.99 once". Quiet: "Restore purchase". One line: "Without it, nothing is locked." (D137)
- (Amended by D161 and D163: Off says why in one sentence, with one grey button under it. After the free nights or once Monthly ended, "Turn Dusk back on", with "$24.99 once, or $4.99 a month" under it by day, opens the purchase sheet: the two options, Lifetime and Monthly, each with its price, one main button for the one chosen ("Buy Lifetime", "Subscribe"), the subscription's terms with Terms of Use and Privacy Policy, "No account. No servers. We never see your data. Without Lifetime or Monthly, nothing is locked, and everything you set up stays.", Restore purchase and Not now. In billing retry, "Apple couldn't renew your Monthly subscription." and "Manage subscription"; when Dusk couldn't check Monthly for a week past its date, "Dusk hasn't been able to check your subscription since Dec 10." and "Check again". While Apple's billing grace keeps Monthly on, Tonight's note "Apple couldn't renew your subscription; Dusk stays on until Dec 20." with Manage subscription, by day. With Monthly renewing, the sheet offers only Lifetime and says "Monthly keeps renewing after this purchase until you cancel it.", and the bought page "Monthly still renews until you cancel it.")

**Settings**
- Sleep window · Home · Keep open · Restore purchase · Privacy policy · Support address · Transition log (until removed) · Version.
- One line under the first three: "Changes apply after tonight's block ends."
- (Amended by D140: each permission row says what it's for, "To lock apps at night" and "So your night starts when you're home", and Apple Health has its row, "Sleep only, read and never written"; "What stays open at night" opens a sheet: "Phone calls, alarms and Emergency SOS work at any hour, whatever is locked." "Apps and sites you didn't choose stay open. Only those on your blocks lock." and each block's apps kept open inside its categories. Keep open is a block's Always open, chosen on its apps screen.)
- (Amended by D141: "Turn Dusk off", "For tonight, a week, or until you turn it on", opens a sheet: "Nothing locks while it's off, and there's no heads-up or Dawn. Your blocks, pauses and settings stay as they are.", in the free nights "Up to 7 nights off won't use your free nights." with the number left, or, when the length goes past them, "3 more nights off don't count. After that, nights off use your free nights." (D146), and "Tonight", "A week", "Until I turn it on", each with "Back on tomorrow at 7:15 am" or "Turn it on from Tonight or Settings."; Turn off, Cancel. While something is locked: "You can turn Dusk off after 7:15 am". While off: "Dusk is off", "Back on …" or "Until you turn it on", and "Turn on", on Tonight too; once the skips are used up, Tonight adds "Nights off now use your free nights. 4 left.", and one notification on that day says "Dusk is still off" / "From tonight, nights off use your free nights. 4 left." (D146).)
- (Amended by D163: what the person has, in the App card: the free nights' row with "Keep Dusk" by day; "Lifetime" · "One payment, no renewal"; or "Monthly" with "Renews Jan 15", "Ends Jan 15", "Apple couldn't renew it", "Not checked since Dec 1" or "Ended Dec 1". A subscriber also has "Lifetime" with its price, by day, and "Manage subscription"; with both, "Monthly still renews Jan 15" under it. Restore stays until Lifetime is found: "Purchase restored." or "Monthly restored.")
- (Amended by D147: "Keep a copy of your nights", a switch, on by default; on, "In your iCloud Keychain, for a reinstall or a new iPhone. Not your sleep from Health"; off, "Only on this iPhone, and deleted with Dusk".)

## 8. Copy rules

Only words a first-time user already knows: blocked, open, unlock, home, away, night. Every line is a fact, a number or a question. Never an adjective about the user. Times in the user's 12- or 24-hour format. All strings in one file.

## 9. Data

On device only. App Group defaults for state; a small append-only log file; Keychain for trial start. No analytics SDK, no crash SDK, no third-party code. The privacy label is "Data Not Collected". Location is used to compute one boolean and is never stored as coordinates beyond the home point.

## 10. Configuration

| Key | Default |
|---|---|
| `window.leadHours` | 8.5 (window start = wake time minus this) |
| `home.radiusMeters` | 150 |
| `home.radiusChoices` | 100 · 150 · 300: the home map's sizes, Small, Medium and Large (D153) |
| `door.waitSeconds` | 90 |
| `door.minutes` | 5 |
| `door.regretSeconds` | 120 |
| `unlocks.max` | 3 |
| `unlocks.refillNights` | 7 |
| `unlocks.weekly` | 0–7: what a block's weekly pauses may be, 0 being none; every block starts at `unlocks.max` (D136) |
| `door.waitChoices` · `door.minuteChoices` | 30, 60, 120, 300 s · 5, 10, 15, 30 min: a day block's wait and length; the night keeps `door.waitSeconds` and `door.minutes` (D136) |
| `door.backupMinutes` | 5: the pause's DeviceActivity interval runs this far past its minutes, at least 15 (D136) |
| `trial.nights` | 7 |
| `off.trialSkips` | 7: nights Dusk was off for that the free nights skip, over all of them; after that, nights off count (D141) |
| `off.warningHour` | 12: the one notice that nights off now use free nights comes at this hour on the day the skips run out (D146) |
| `ledger.firstYear` · `ledger.tapsPerNight` · `ledger.shareAfterDays` | 2026 · 8 · 2: the night ledger's first year item, the latest reach times it keeps a night, and the days from a phone's first own night before it makes a missing iCloud copy (D143) |
| `dawn.minutes` · `dawn.afterMinutes` | 30 · 30 (D123) |
| `dawn.startBattery` · `dawn.stopBattery` | 40% · 20%, unplugged (D123) |
| `dawn.holdSeconds` · `dawn.tapSeconds` · `dawn.previewSeconds` | 3 · 10 · 15 (D123) |
| `dawn.leaveBrightness` | 10%: the most Dawn hands back in the dark part (D134) |
| `band.fadeSeconds` | 6: a confirmation, or the note after "Not now", stays this long on Tonight, then fades (D137) |
| `band.lastNightHours` | 5: last night's row stays this long after a night that ended after noon, as a 7 am wake keeps it until noon (D140) |
| `blocks.maxKeptOpen` | 10: apps and sites one block keeps open inside its categories, apart from the 40 (D140) |
| `helpers.swellIntensity` · `helpers.swellSharpness` | 0.5 · 0.1: breathing without sound's swell at its top, soft and low (D140) |
| `sky.tonightDayFromHour` | 8: Tonight's sky is a day sky from this hour until `sky.eveningFromHour` (D144); Light has no sky at any hour (D167) |
| `sky.tonightStarsFrom` · `sky.tonightStarsUpTo` | 25 · 60: Tonight's background stars, from the first night to about 100 nights lit (D144) |
| `sky.tonightBrightnessFrom` · `sky.tonightBrightnessUpTo` | 0.45 · 0.85: their opacity over the same nights, each star a share of it |
| `sky.tonightGrowthNights` | 33: about 95% of the growth by three times this many nights lit |
| `sky.tonightRadiusFrom` · `sky.tonightRadiusUpTo` · `sky.tonightGlowShare` | 0.8 · 1.6 pt · 0.1: the stars' radii, and the share a quarter larger with a soft glow |
| `sky.overscrollFarDepth` · `sky.overscrollNearDepth` | 0.35 · 0.7: pulled past the top, the space above the sky's far and near stars come down at these shares of the pull (D154) |
| `sky.overscrollField` · `sky.overscrollFarStars` · `sky.overscrollNearStars` | 480 pt · 90 · 40: that space's star field (D154) |
| `sky.tonightNebulaDrift` · `sky.tonightNebulaPeriod` · `sky.tonightNebulaFrameRate` | 8 pt · 80 s · 10: Tonight's nebula drifts at most this far, once round in this long, moved this many times a second (D145) |
| `sky.tonightTiltDust` · `sky.tonightTiltFaint` · `sky.tonightTiltBright` | 6 · 4 · 2 pt: how far a tilt of the phone moves the dust, the faint stars and the glowing stars, at most (D169) |
| `record.lateMinutes` · `record.arrivalMinutes` · `record.nights` | 5 · 10 · 30: a lock this late is still on time, this long after an arrival home too, counted over this many nights (D171) |
| `sky.tonightTiltReach` · `sky.tonightTiltFollowSeconds` · `sky.tonightTiltRestSeconds` · `sky.tonightTiltRate` | 0.35 of gravity (about 20°) · 0.2 s · 4 s · 30: the tilt that gets about three quarters of the way, how fast the stars follow, how fast they settle back, and readings a second (D169) |
| `sky.tonightDayStars` · `sky.tonightDayBrightness` | 6 · 0.25: by day in Dark, the first few stars, faint |
| `flows.offers` | 1: "Not now" on a one-time flow is final, as on every offer (D137) |
| `off.weekNights` | 7: "A week" off is back when the night this many on, tonight's the first, ends (D141) |
| `off.keepDays` · `off.kept` | 14 · 30: ended turn offs kept this many days for the nights' dots and records, at most this many (D141) |
| `clock.launchRepeatSeconds` | 5 s: opened this soon after launching, Dusk doesn't wake the engine a second time (D158) |
| `lockScreen.horizonHours` · `lockScreen.maxEntries` · `lockScreen.retryMinutes` | 36 · 12 · 15: the Lock Screen widget's timeline looks 36 hours ahead with at most 12 changes of line; a state that can't be read is tried again in 15 minutes (D159) |
| `price` | Set in App Store Connect only (D34, D163): Lifetime $24.99, Monthly $4.99 a month; the app shows StoreKit's and holds no price of its own |
| `subscription.checkGraceDays` | 7: past the end StoreKit last gave, a renewing Monthly keeps nights locking this long while Dusk can't check, then Dusk is Off until it hears again; a cancelled one ends at its date (D163) |
| `subscription.noticeHour` | 12: the notice that opening Dusk checks the subscription comes at this hour the day before that grace runs out, never inside the night's hours (D163) |

## 11. Tests

Unit tests for what can be wrong silently: window maths across midnight, daylight-saving changes and time-zone travel; the block state function (home × window × entitled) and reconcile after every kind of missed event; door spend, regret return and refill counting; trial night counting across reinstall; being entitled (Lifetime or Monthly, StoreKit's renewal states), the grace after Monthly's date, its lapse, a night begun before it, and the morning it lapses (D163). No UI tests.

Device protocol, two phones, five nights, read from the transition log: home at window start; arrive after start; leave and return mid-window; restart mid-window; force-quit; Low Power Mode; airplane mode overnight; location downgraded; door used, door cancelled, door regretted. **Pass:** every expected transition within two minutes, no missed block-on, and no block on after the window ends.

## 12. Build order

1. Strip: remove everything in §2 "Out". The app builds and launches to an empty screen.
2. Trigger: window, home, block, reconcile, transition log. **Hand over an installable build this day;** device testing starts and runs alongside the rest.
3. Verify the six unknowns in §5 and write the findings down. Adjust §6 if needed.
4. Setup screens.
5. Status screen and block-screen copy.
6. The door, with supply, regret and refill.
7. Trial, purchase, restore, trial-ended screen.
8. Settings.
9. Accessibility pass: Dynamic Type, VoiceOver labels, both appearances.
10. Privacy policy page, store listing text, review notes (personal self-control tool; location used only for home or away; one-time purchase after the stated free nights, D78; Lifetime or Monthly, D163).

One pull request per step. Files small. Comments say why, never what.

## 13. Stop and ask

- Any missed or late transition in the device protocol.
- Any §5 unknown that comes back differently from what §6 assumes, especially calls and alarms during a block.
- Apple's rules ruling out the trial-then-purchase form or the location use.
- Anything on the removal list that turns out to be needed.

Otherwise decide, record it in `docs/decisions.md`, and continue.
