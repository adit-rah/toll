# The free nights, their end and the purchase

**What it's for:** 7 nights free, then one purchase at the App Store's price. The app states only the price StoreKit gives (`displayPrice`), so a price set in App Store Connect needs no update; until StoreKit answers, the lines say "one purchase" and the sheet "One purchase", with no number. The free nights' start is kept in the phone's Keychain and in iCloud Keychain, so deleting the app or moving to a new phone on the same Apple ID doesn't start them again. Nothing is sold while anything is blocked. When the free nights end, Dusk is Off until bought; buying, restoring or an Ask to Buy approval turns it back on.

**Implements:** P-1 to P-4, D7 (the deal stated in full), D23 (entitlement worked out at every wake), D33 (selling only when nothing blocks), D34 (the price), D50 (setup promises only what's left), D74 (Off, not "Paused"), D78 and D82 (both Keychain copies, earliest wins; the nights back to 7 on 2026-11-30), D84 (the sheet hides zeros; "Purchase restored."), D87 (outcomes keep the offer's height), D127 (paying is said upfront: P-5's and D33's "no prompts to buy before the free nights end" is withdrawn, so Welcome's "Buy it now" is a plain option; the pill still hides while anything is blocked), D129 (once the free nights are over, the sheet leads with the person's own nights).

**Code:** `TollCore/Domain/Trial.swift`, `TrialStart.swift`; `Engine.reconcile` (`Trial.isEntitled`); `HomeSnapshot.pill`, `FreeNights`; `TollCore/App/StoreAnswer.swift` (which failure is which), `Persist/StoreLog.swift`; `TollData/Purchase/Purchase.swift` (`Purchase`, `TrialClock`), `Keychain/Keychain.swift`; `TollCore/App/PurchaseWeek.swift` (`HomeSnapshot.purchaseWeek`); `TollFeatures/Purchase/PurchaseSheet.swift`, `PurchaseLead.swift`; `AppModel.start`, `foreground`, `buy`, `restore`, `setPurchased`; `Settings/SettingsView.swift` (Free nights, Restore).

## The free nights and their end

```mermaid
flowchart TD
  done(["Onboarding's Done"]) --> begin[("Keychain: the free nights' start, this phone and iCloud;<br/>the earliest on record wins, else now")]
  begin --> stateStart[("state.json: trial.start")]
  launch(["Every launch and foreground"]) --> settle[("Keychain: both copies set to the earliest;<br/>state.json: trial.start the earlier of the two")]
  stateStart --> during["Tonight: Night 5 of 7 free, segments, in the bar<br/>render: home-first-week"]
  during -->|"the pill"| sheet["The purchase sheet<br/>render: home-pill-purchase"]
  during -.->|"the 7th night is next"| lastNight["Tonight: Last free night tonight, amber<br/>render: home-last-night"]
  lastNight -->|"the pill"| sheet
  lastNight -.->|"its end: the first wake after it (monitor, app or block screen)"| notEntitled[("reconcile: entitled false; every shield off; nothing scheduled to block")]
  notEntitled --> offState["Tonight: Dusk is off this morning; Turn Dusk back on · $9.99 once, for good<br/>(One purchase, for good until StoreKit answers); no other card, no last night's row<br/>render: home-paused"]
  offState -->|"Turn Dusk back on"| sheet
  notEntitled --> sleepFrozen["Your sleep: Your free nights, one row of seven dots<br/>render: sleep-after-trial"]
  settingsRow["Settings: Free nights · Night 5 of 7, $9.99 once (Keep it until StoreKit answers)<br/>render: settings"]
  settingsRow -->|"$9.99 once"| sheet
```

No pill shows while any block is on, while away, or with no night (D33, D75). Off also stops the heads-up ([heads-up.md](heads-up.md)), the Tonight cards ([tonight.md](tonight.md)) and every one-time flow (`Flows.calm`).

**The morning the free nights end** is also the first week's: one thing at a time (`TrialEndOrderTests`).
1. Unbought: Off and "Turn Dusk back on" only. No card, no last night's row, no one-time flow; Your sleep keeps the 7 nights' sky and dots.
2. Bought that morning: last night's row comes back, with the 7-night landmark if every free night ran. Monday's card shows only if the gap changed this week (it's about tonight).
3. Personal timing's card ([once-personal-timing.md](once-personal-timing.md)) waits for the next day. Bought on a later day, it can follow the purchase that day.

## Buying and restoring

```mermaid
flowchart TD
  sheet["The purchase sheet: free nights as segments, the nights blocked and taps if above 0,<br/>what buying keeps, its terms; $9.99 once (One purchase until StoreKit answers), Keep it, Restore purchase<br/>render: purchase, purchase-no-price"]
  sheet -.->|"the free nights are over (Tonight says Dusk is off) and at least one of them was blocked (D129)"| sheetEnded["The same sheet, led by the person's sky: a star per blocked free night, evening light,<br/>6 nights blocked on the land; one quiet line, You reached for a blocked app 14 times (if any);<br/>then Keep your nights., what buying keeps, the price and the buttons as before;<br/>no eyebrow, no free-night segments, no two counts<br/>render: purchase-ended"]
  sheetEnded -->|"Keep it"| lookup
  sheetEnded -->|"Restore purchase"| sync
  sheet -->|"Keep it"| lookup{{"App Store: the product (its price first, if the sheet has none)"}}
  lookup -.->|"given"| payment{{"App Store payment sheet"}}
  lookup -.->|"nothing, or an error: offline, or not set up in App Store Connect"| unanswered["The App Store didn't answer: Try again, Not now<br/>render: purchase-unanswered"]
  payment -.->|"cancelled"| sheet
  payment -.->|"bought"| bought[("state.json: trial.purchased; reconcile: entitled")]
  payment -.->|"Ask to Buy: waiting for a parent"| pending["Waiting for approval<br/>render: purchase-pending"]
  payment -.->|"no network"| unanswered
  payment -.->|"refused, or unverified"| failed["The purchase didn't go through: Try again, Not now<br/>render: purchase-failed"]
  failed -->|"Try again"| lookup
  failed -->|"Not now"| closed(["Sheet closes"])
  unanswered -->|"Try again"| lookup
  unanswered -->|"Not now"| closed
  unanswered -.-> storeLog[("store.jsonl: StoreKit's words, the latest 20<br/>Settings' activity log, testing only")]
  failed -.-> storeLog
  pending -->|"OK"| closed
  bought --> doneSheet["Every night is yours: Dusk keeps blocking your apps every night; all segments filled; Done<br/>render: purchase-done"]
  doneSheet -->|"Done"| closed
  sheet -->|"Restore purchase"| sync{{"App Store sync (may ask for the Apple Account)"}}
  sync -.->|"found"| bought
  sync -.->|"none"| restoreNone["No purchase found: OK<br/>render: purchase-restore-none"]
  sync -.->|"an error (also logged)"| storeLog
  restoreNone -->|"OK"| sheet

  updates(["Later, with Dusk running: StoreKit transaction updates<br/>(Ask to Buy approved, a refund, a purchase on another phone)"]) -.-> recheck{"A current, verified, unrevoked purchase?"}
  foreground(["Every foreground"]) -.-> recheck
  recheck -->|"yes"| bought
  recheck -->|"no"| unbought[("state.json: trial.purchased off; Off again if the free nights are over")]

  settingsRestore["Settings: Restore purchase<br/>render: settings"]
  settingsRestore -->|"tap"| sync2{{"App Store sync"}}
  sync2 -.->|"found"| restored["Settings: Purchase restored. (row stays this visit)<br/>render: none"]
  sync2 -.->|"none"| restoreNoneSmall["No purchase found (374 pt)<br/>render: none"]
  sync2 -.->|"found"| bought

  classDef system stroke-dasharray: 5 3
  class lookup,payment,sync,sync2 system
```

Welcome's "Already bought it? Restore" is the same restore; see [onboarding.md](onboarding.md).

While the free nights run, or when none of them was blocked, the sheet is the first one above: the eyebrow, the segments and the counts. Once they are over it leads with the person's own nights instead (`PurchaseWeek`, `PurchaseLead`, D129), a picture of what they did with nothing said about losing it; the lead takes the segments' and the counts' place, so the sheet keeps its height.

Every outcome's button sits on the offer's "Keep it" line (#135): the terms left the bar for the scrolling content, and an outcome with one button keeps the restore link's room under it, empty (`LinkRoom`). There is no spinner in "Keep it" while the App Store answers: a spinner loops, which design §2.5 never allows; the button dims until Apple's sheet appears (#129).

## Doubts
- **A restore that couldn't reach the App Store** still says "No purchase found", from what the phone already has; the activity log keeps StoreKit's words. Telling it apart on screen, as buying now does, is left for a later change.
- **An approved Ask to Buy reaches Dusk only while it runs** (`Transaction.updates`) or at the next foreground. Until then the monitor still treats the night as Off, so a night can stay unlocked after approval if Dusk isn't opened. Intended (#141): the extensions never import StoreKit (spec §9, CLAUDE.md), and the pending sheet already asks the person to come back; proposed for the decisions log.
- **A refund while Dusk stays closed** keeps blocking until the next foreground: the extensions read `trial.purchased` from the state file, and only the app asks StoreKit.
- **The free nights after the trial on Your sleep** ("Your free nights"): `sleep-after-trial`.
- **The Off state's name in code:** `home-paused` is the render id for Off, and night records call it `dusk.paused` (see `data.md`). Both predate D74's rename; the pause itself is `door` in code.
