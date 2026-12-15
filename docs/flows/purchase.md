# The free nights, their end and the purchase

**What it's for:** 7 nights free, then one purchase at the App Store's price. The app states only the price StoreKit gives (`displayPrice`), so a price set in App Store Connect needs no update; until StoreKit answers, the lines say "one purchase" and the sheet "One purchase", with no number. The free nights' start is kept in the phone's Keychain and in iCloud Keychain, so deleting the app or moving to a new phone on the same Apple ID doesn't start them again. Nothing is sold while anything is blocked. When the free nights end, Dusk is Off until bought; buying, restoring or an Ask to Buy approval turns it back on.

**Implements:** P-1 to P-4, D141 (up to 7 nights off skipped, decided by trusted time, their end stored, never lifting a block part way), D7 (the deal stated in full), D23 (entitlement worked out at every wake), D33 (selling only when nothing blocks), D34 (the price), D50 (setup promises only what's left), D74 (Off, not "Paused"), D78 and D82 (both Keychain copies, earliest wins; the nights back to 7 on 2026-11-30), D84 (the sheet hides zeros; "Purchase restored."), D87 (outcomes keep the offer's height), D130 (Off runs nothing: no schedule, no place watched), D133 (Not now on the offer; the price waits out the night; Welcome's pages), D157 (the success haptic, only when confirmed).

**Code:** `TollCore/Domain/Trial.swift`, `TrialStart.swift`; `Engine.reconcile` (`Trial.isEntitled`); `HomeSnapshot.pill`, `sells`, `FreeNights`; `TollCore/App/Selling.swift` (no price at night); `TollCore/App/StoreAnswer.swift` (which failure is which, and `PurchasePage`, which page it lands on), `Persist/StoreLog.swift`; `TollData/Purchase/Purchase.swift` (`Purchase`, `TrialClock`), `Keychain/Keychain.swift`; `TollFeatures/Purchase/PurchaseSheet.swift`, `PurchasePages.swift` (every outcome page); `AppModel.start`, `foreground`, `buy`, `restore` (the success haptic, D157), `setPurchased`; `Settings/SettingsView.swift` (Free nights, Restore).

## The free nights and their end

```mermaid
flowchart TD
  done(["Onboarding's Done"]) --> begin[("Keychain: the free nights' start, this phone and iCloud;<br/>the earliest on record wins, else now")]
  begin --> stateStart[("state.json: trial.start")]
  launch(["Every launch and foreground"]) --> settle[("Keychain: both copies set to the earliest;<br/>state.json: trial.start the earlier of the two")]
  stateStart --> during["Tonight: Night 5 of 7 free, segments, in the bar<br/>render: home-first-week"]
  during -->|"the pill, while nothing is locked and not in the night's hours (D137)"| sheet["The purchase sheet<br/>render: home-pill-purchase"]
  during -.->|"the 7th night is next (a night Dusk was off for is skipped, at most 7, D141)"| lastNight["Tonight: Last free night tonight, amber<br/>render: home-last-night"]
  lastNight -->|"the pill, the same way"| sheet
  lastNight -.->|"its end: the first wake after it (monitor, app or block screen)"| notEntitled[("reconcile: entitled false, and trial.ended kept (D141); a block begun before it runs to its end,<br/>then every shield off, every DeviceActivity schedule stopped and no place watched until bought (D130)")]
  notEntitled --> offState["Tonight: Dusk is off this morning; Turn Dusk back on (grey, the state's row, D161)<br/>over $9.99 once, for good (One purchase, for good until StoreKit answers); no other card, no last night's row<br/>render: home-paused"]
  offState -.->|"inside the night's lock hours"| offNight["The same button without its price<br/>render: home-paused-night"]
  offNight -->|"Turn Dusk back on"| sheet
  offState -->|"Turn Dusk back on"| sheet
  notEntitled --> sleepFrozen["Your sleep: Your free nights, one row of seven dots<br/>render: sleep-after-trial"]
  settingsRow["Settings: Free nights · Night 5 of 7, $9.99 once (Keep it until StoreKit answers);<br/>no price while anything blocks or in the night's lock hours (Selling)<br/>render: settings"]
  settingsRow -->|"$9.99 once"| sheet
```

The pill shows every free night (D137), but opens nothing while any block is on, while away, or in the night's lock hours: there it's a plain label with no chevron (D33, D75, D133); with no night there's no pill; Settings' price and the one under Off's Turn Dusk back on follow the same rule (`Selling`), and the way to the sheet stays. Off also stops the heads-up ([heads-up.md](heads-up.md)), the Tonight cards ([tonight.md](tonight.md)) and every one-time flow (`Flows.calm`).

**The morning the free nights end** is also the first week's: one thing at a time (`TrialEndOrderTests`).
1. Unbought: Off and "Turn Dusk back on" only. No card, no last night's row, no one-time flow; Your sleep keeps the 7 nights' sky and dots.
2. Bought that morning: last night's row comes back, with the 7-night landmark if every free night ran. Monday's card shows only if the gap changed this week (it's about tonight).
3. Personal timing's card ([once-personal-timing.md](once-personal-timing.md)) waits for the next day. Bought on a later day, it can follow the purchase that day.

## Buying and restoring

```mermaid
flowchart TD
  sheet["The purchase sheet: free nights as segments, the nights locked and taps if above 0,<br/>what buying keeps, its terms; $9.99 once (One purchase until StoreKit answers), Keep it,<br/>Restore purchase · Not now side by side (at accessibility sizes Restore scrolls with the terms)<br/>render: purchase, purchase-no-price"]
  sheet -->|"Not now, or a swipe"| closed
  sheet -->|"Keep it"| lookup{{"App Store: the product (its price first, if the sheet has none)"}}
  lookup -.->|"given"| payment{{"App Store payment sheet"}}
  lookup -.->|"nothing, or an error: offline, or not set up in App Store Connect"| unanswered["The App Store didn't answer: Try again, Not now<br/>render: purchase-unanswered"]
  payment -.->|"cancelled"| sheet
  payment -.->|"bought: the success haptic (D157)"| bought[("state.json: trial.purchased; reconcile: entitled")]
  payment -.->|"Ask to Buy: waiting for a parent"| pending["Waiting for approval<br/>render: purchase-pending"]
  payment -.->|"no network"| unanswered
  payment -.->|"refused"| failed["The purchase didn't go through: Try again, Not now<br/>render: purchase-failed"]
  payment -.->|"bought, but the transaction couldn't be verified"| unconfirmed["The purchase couldn't be confirmed: If you were charged, restore the purchase, which never charges.<br/>Restore purchase, Not now<br/>render: purchase-unconfirmed"]
  unconfirmed -->|"Restore purchase"| sync
  unconfirmed -->|"Not now"| closed
  unconfirmed -.-> storeLog
  failed -->|"Try again"| lookup
  failed -->|"Not now"| closed(["Sheet closes"])
  unanswered -->|"Try again"| lookup
  unanswered -->|"Not now"| closed
  unanswered -.-> storeLog[("store.jsonl: StoreKit's words, the latest 20<br/>Settings' activity log, testing only")]
  failed -.-> storeLog
  pending -->|"OK"| closed
  bought --> doneSheet["Every night is yours: Dusk keeps locking your apps every night; all segments filled; Done<br/>render: purchase-done"]
  doneSheet -->|"Done"| closed
  sheet -->|"Restore purchase"| sync{{"App Store sync (may ask for the Apple Account)"}}
  sync -.->|"a purchase on the phone, whatever the sync said: the success haptic (D157)"| bought
  sync -.->|"answered: none"| restoreNone["No purchase found: OK<br/>render: purchase-restore-none"]
  sync -.->|"sign-in closed"| sheet
  sync -.->|"no answer: offline, or StoreKit's error; none on the phone"| restoreUnanswered["The App Store didn't answer: Check you're online, then try again.<br/>Try again, Not now<br/>render: purchase-restore-unanswered"]
  restoreUnanswered -->|"Try again"| sync
  restoreUnanswered -->|"Not now"| closed
  restoreUnanswered -.-> storeLog
  restoreNone -->|"OK"| sheet

  updates(["Later, with Dusk running: StoreKit transaction updates<br/>(Ask to Buy approved, a refund, a purchase on another phone)"]) -.-> recheck{"A current, verified, unrevoked purchase?"}
  foreground(["Every foreground"]) -.-> recheck
  recheck -->|"yes"| bought
  recheck -->|"no"| unbought[("state.json: trial.purchased off; Off again if the free nights are over")]

  settingsRestore["Settings: Restore purchase<br/>render: settings"]
  settingsRestore -->|"tap"| sync2{{"App Store sync"}}
  sync2 -.->|"found: the success haptic (D157)"| restored["Settings: Purchase restored. (row stays this visit)<br/>render: none"]
  sync2 -.->|"answered: none"| restoreNoneSmall["No purchase found: OK (374 pt)<br/>render: none"]
  sync2 -.->|"no answer"| unansweredSmall["The App Store didn't answer: Try again, Not now (374 pt)<br/>render: settings-restore-unanswered"]
  unansweredSmall -->|"Try again: none found"| restoreNoneSmall
  unansweredSmall -->|"Try again: found: the success haptic"| restored
  sync2 -.->|"found"| bought

  classDef system stroke-dasharray: 5 3
  class lookup,payment,sync,sync2 system
```

Welcome's "Already bought it? Restore" is the same restore, with Settings' small sheets; Welcome's "Buy it now" shows these same pages at 374 pt over Welcome when it isn't bought or closed, then setup goes on (`WelcomeBuySheet`, D133); see [onboarding.md](onboarding.md).

**The success haptic** (D157) plays once when the App Store confirms a purchase or a restore, from `AppModel.buy` and `restore`, whichever sheet asked: `PurchaseOutcome.succeeded` and `RestoreOutcome.succeeded` (`StoreAnswerTests`). Never on Ask to Buy waiting, a refusal, no answer, an unverified transaction or "No purchase found", and never for a purchase that arrives on its own (an Ask to Buy approval, another phone), which may come at night.

**Which restore page** is `RestoreOutcome` (`StoreAnswerTests`): a purchase the phone holds is restored even if the sync failed; otherwise "No purchase found" only when the App Store answered, and "The App Store didn't answer" when the sync failed. Closing the App Store's sign-in changes nothing, as closing Apple's payment sheet doesn't (#201).

Every outcome's button sits on the offer's "Keep it" line (#135): the terms left the bar for the scrolling content, and an outcome with one button keeps the restore link's room under it, empty (`LinkRoom`). There is no spinner in "Keep it" while the App Store answers: a spinner loops, which design §2.5 never allows; the button dims until Apple's sheet appears (#129).

## Doubts
- **An approved Ask to Buy reaches Dusk only while it runs** (`Transaction.updates`) or at the next foreground. Until then the night stays Off: with the free nights over, no schedule wakes the monitor (D130), so a night can stay unlocked after approval if Dusk isn't opened. Intended (#141): the extensions never import StoreKit (spec §9, CLAUDE.md), and the pending sheet already asks the person to come back; proposed for the decisions log.
- **A refund while Dusk stays closed** keeps blocking until the next foreground: the extensions read `trial.purchased` from the state file, and only the app asks StoreKit.
- **The free nights after the trial on Your sleep** ("Your free nights"): `sleep-after-trial`.
- **The Off state's name in code:** `home-paused` is the render id for Off, and night records call it `dusk.paused` (see `data.md`). Both predate D74's rename; the pause itself is `door` in code.
