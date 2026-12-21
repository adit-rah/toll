# The free nights, their end, and paying

**What it's for:** 7 nights free, then a choice of two (D163): **Legacy Edition**, bought once, or **Monthly**, renewing until cancelled. The free nights need no payment details and nothing is charged when they end; Dusk turns off until the person chooses. The app states only the prices StoreKit gives (`displayPrice`, and Monthly's `subscriptionPeriod` for "a month"), so a price or a sale set in App Store Connect needs no update; until StoreKit answers, the words say "One purchase" and "Renews each month", with no number. The free nights' start is kept in the phone's Keychain and in iCloud Keychain, so deleting the app or moving to a new phone on the same Apple ID doesn't start them again. Nothing is sold while anything is blocked or in the night's hours. When the free nights end, or Monthly lapses, Dusk is Off until paid for; buying, subscribing, restoring, renewing or an Ask to Buy approval turns it back on.

**Implements:** P-1 to P-4 as amended by D163 and D164 (Monthly first and chosen), D141 (up to 7 nights off skipped, decided by trusted time, their end stored, never lifting a block part way), D7 (the deal stated in full), D23 (entitlement worked out at every wake), D33 (selling only when nothing blocks), D34 (prices only from StoreKit), D50 (setup promises only what's left), D74 (Off, not "Paused"), D78 and D82 (both Keychain copies, earliest wins; the nights back to 7 on 2026-11-30), D84 (the sheet hides zeros), D87 (outcomes keep the offer's height), D130 (Off runs nothing: no schedule, no place watched), D133 (Not now on the offer; the price waits out the night), D157 (the success haptic, only when confirmed), D161 (Off's one sentence and one button), D163 (the two options, being entitled, the grace after Monthly's date, the billing note, the warning before paying twice).

**Code:** TollCore `Domain/Trial.swift`, `TrialStart.swift`, `Subscription.swift` (`StoreProduct`, `Subscription`: entitled, its lapse, `ended`); `App/StoreReading.swift` (what StoreKit said, and what Dusk keeps of it); `App/StorePrices.swift`; `App/PurchaseChoice.swift` (the choice); `App/PlanSnapshot.swift` (Settings' rows); `Engine.reconcile` (`Trial.isEntitled`, `Trial.advance`); `HomeSnapshot.pill`, `sells`, `billingUntil`, `Lapse` (`HomeSnapshot+Off.swift`), `FreeNights`; `App/Selling.swift` (no price at night); `App/StoreAnswer.swift` (which failure is which, and `PurchasePage`); `Persist/StoreLog.swift`; `Copy+Plans.swift`, `Copy+Trial.swift`. TollData `Purchase/Purchase.swift` (`read`, `prices`, `buy`, `restore`, `watch`, `manageSubscriptions`), `Purchase/TrialClock.swift`, `Keychain/Keychain.swift`. TollFeatures `Purchase/PurchaseSheet.swift`, `PlanOptions.swift`, `PurchaseParts.swift` (the terms), `PurchasePages.swift` (every outcome page); `Home/OffButton.swift`; `App/AppModel+Purchase.swift` (`apply`, `buy`, `restore`, `manageSubscriptions`, `checkStore`; the success haptic, D157); `Settings/SettingsView+Plan.swift`.

## The free nights and their end

```mermaid
flowchart TD
  done(["Onboarding's Done"]) --> begin[("Keychain: the free nights' start, this phone and iCloud;<br/>the earliest on record wins, else now")]
  begin --> stateStart[("state.json: trial.start")]
  launch(["Every launch and foreground"]) --> settle[("Keychain: both copies set to the earliest;<br/>state.json: trial.start the earlier of the two")]
  stateStart --> during["Tonight: Night 5 of 7 free, segments, in the bar<br/>render: home-first-week"]
  during -->|"the pill, while nothing is locked and not in the night's hours (D137)"| sheet["The purchase sheet: the choice<br/>render: home-pill-purchase"]
  during -.->|"the 7th night is next (a night Dusk was off for is skipped, at most 7, D141)"| lastNight["Tonight: Last free night tonight, amber<br/>render: home-last-night"]
  lastNight -->|"the pill, the same way"| sheet
  lastNight -.->|"its end: the first wake after it (monitor, app or block screen)"| notEntitled[("reconcile: entitled false, and trial.ended kept (D141); a block begun before it runs to its end,<br/>then every shield off, every DeviceActivity schedule stopped and no place watched until paid for (D130)")]
  notEntitled --> offState["Tonight: Dusk is off; 'Your free nights ended this morning.'; Turn Dusk back on (grey, D161)<br/>over '$24.99 once, or $4.99 a month' ('One purchase, or monthly' until StoreKit answers); no other card, no last night's row<br/>render: home-paused"]
  offState -.->|"inside the night's lock hours"| offNight["The same button without the prices<br/>render: home-paused-night"]
  offNight -->|"Turn Dusk back on"| sheet
  offState -->|"Turn Dusk back on"| sheet
  notEntitled --> sleepFrozen["Your sleep: Your free nights, one row of seven dots<br/>render: sleep-after-trial"]
  settingsRow["Settings: Free nights · Night 5 of 7 and Keep Dusk;<br/>no Keep Dusk while anything blocks or in the night's lock hours (Selling)<br/>render: settings"]
  settingsRow -->|"Keep Dusk"| sheet
```

The pill shows every free night (D137), but opens nothing while any block is on, while away, or in the night's lock hours: there it's a plain label with no chevron (D33, D75, D133); with no night there's no pill, nor once anything is paid for (a subscriber in the free nights has none, D163). Settings' Keep Dusk and the prices under Off's Turn Dusk back on follow the same rule (`Selling`), and the way to the sheet stays. Off also stops the heads-up ([heads-up.md](heads-up.md)), the Tonight cards ([tonight.md](tonight.md)) and every one-time flow (`Flows.calm`).

**The morning the free nights end** is also the first week's: one thing at a time (`TrialEndOrderTests`).
1. Unbought: Off and "Turn Dusk back on" only. No card, no last night's row, no one-time flow; Your sleep keeps the 7 nights' sky and dots.
2. Paid for that morning: last night's row comes back, with the 7-night landmark if every free night ran. Monday's card shows only if the gap changed this week (it's about tonight).
3. Personal timing's card ([once-personal-timing.md](once-personal-timing.md)) waits for the next day. Paid for on a later day, it can follow the purchase that day.

## The choice, buying and restoring

```mermaid
flowchart TD
  sheet["The purchase sheet: free nights as segments, the nights locked and taps if above 0 (while nothing is paid for);<br/>Monthly · $4.99 a month · Renews until you cancel (first and chosen, D164) and Legacy Edition · $24.99 once · One payment, no renewal;<br/>the subscription's terms, Terms of Use ↗, Privacy Policy ↗; No account, No servers, Without Legacy Edition or Monthly, nothing is locked (one footnote);<br/>beside the button 'Legacy Edition, $24.99 once.' or 'Monthly, $4.99 a month, renews until you cancel.';<br/>Buy Legacy Edition or Subscribe; Restore purchase · Not now (at accessibility sizes Restore scrolls with the terms)<br/>render: purchase, purchase-legacy, purchase-no-price"]
  sheet -->|"an option: the tick and the edge move to it, the button and the line beside it change, nothing moves"| sheet
  sheet -->|"Not now, or a swipe"| closed
  sheet -->|"Terms of Use, Privacy Policy"| web{{"Safari: Apple's licence agreement, Dusk's privacy page"}}
  sheet -->|"Buy Legacy Edition / Subscribe"| lookup{{"App Store: the product (its price first, if the sheet has none)"}}
  lookup -.->|"given"| payment{{"App Store payment sheet"}}
  lookup -.->|"nothing, or an error: offline, or not set up in App Store Connect"| unanswered["The App Store didn't answer: Try again, Not now<br/>render: purchase-unanswered"]
  payment -.->|"cancelled"| sheet
  payment -.->|"bought or subscribed and verified: the success haptic (D157)"| bought[("StoreKit read again, the new transaction added;<br/>state.json: trial.purchased (Legacy Edition) or trial.subscription (Monthly); reconcile: entitled")]
  payment -.->|"Ask to Buy: waiting for a parent"| pending["Waiting for approval<br/>render: purchase-pending"]
  payment -.->|"no network"| unanswered
  payment -.->|"refused"| failed["The purchase didn't go through: Try again, Not now<br/>render: purchase-failed"]
  payment -.->|"bought, but the transaction couldn't be verified"| unconfirmed["The purchase couldn't be confirmed: If you were charged, restore the purchase, which is free.<br/>Restore purchase, Not now<br/>render: purchase-unconfirmed"]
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
  bought --> doneSheet["Purchase complete: Dusk will keep locking your apps at night; all segments filled; Done<br/>render: purchase-done"]
  doneSheet -->|"Done"| closed
  sheet -->|"Restore purchase"| sync{{"App Store sync (may ask for the Apple Account)"}}
  sync -.->|"Legacy Edition, or Monthly letting nights lock, whatever the sync said: the success haptic (D157)"| bought
  sync -.->|"answered: none"| restoreNone["No purchase found: If you bought or subscribed with another Apple Account, sign in with that one in Settings. OK<br/>render: purchase-restore-none"]
  sync -.->|"sign-in closed"| sheet
  sync -.->|"no answer: offline, or StoreKit's error; none on the phone"| restoreUnanswered["The App Store didn't answer: Check you're online, then try again.<br/>Try again, Not now<br/>render: purchase-restore-unanswered"]
  restoreUnanswered -->|"Try again"| sync
  restoreUnanswered -->|"Not now"| closed
  restoreUnanswered -.-> storeLog
  restoreNone -->|"OK"| sheet

  subscriber["With Monthly renewing (or retrying): Monthly marked 'Yours now', not choosable; Legacy Edition chosen;<br/>'Monthly keeps renewing after this purchase until you cancel it.' with Manage subscription<br/>render: purchase-subscriber"]
  subscriber -->|"Buy Legacy Edition"| lookup
  subscriber -->|"Manage subscription"| manage{{"Apple's subscription sheet (AppStore.showManageSubscriptions)"}}
  bought -.->|"Legacy Edition bought with Monthly still renewing"| beside["Purchase complete: 'Monthly still renews until you cancel it.'; Done; Manage subscription<br/>render: purchase-done-beside"]
  beside -->|"Manage subscription"| manage
  beside -->|"Done"| closed
  manage -.->|"closed"| reread[("StoreKit read again; state.json follows")]

  settingsRestore["Settings: Restore purchase (until Legacy Edition is found)<br/>render: settings"]
  settingsRestore -->|"tap"| sync2{{"App Store sync"}}
  sync2 -.->|"found: the success haptic (D157)"| restored["Settings: Purchase restored. or Monthly restored. (row stays this visit)<br/>render: none"]
  sync2 -.->|"answered: none"| restoreNoneSmall["No purchase found: OK (374 pt)<br/>render: none"]
  sync2 -.->|"no answer"| unansweredSmall["The App Store didn't answer: Try again, Not now (374 pt)<br/>render: settings-restore-unanswered"]
  unansweredSmall -->|"Try again: none found"| restoreNoneSmall
  unansweredSmall -->|"Try again: found: the success haptic"| restored
  sync2 -.->|"found"| bought

  classDef system stroke-dasharray: 5 3
  class lookup,payment,sync,sync2,manage,web system
```

Setup's deal (D165), after Dusk, shows the same choice (`PlanOptions`, `PurchaseChoice`: its order and default) and the same terms (`PurchaseTerms`), above Start my 7 free nights, then the chosen option's own button (Subscribe or Buy Legacy Edition) and Restore purchase. That button buys the option chosen straight away: bought, setup goes on; Apple's sheet closed, the deal stays; any other answer opens this sheet on its page over the deal (`overDeal`), whose Ask to Buy line follows what the deal said of the free nights (`Copy.Purchase.pending`), and setup goes on when it closes. Its Restore purchase is the same restore, with Settings' small sheets; see [onboarding.md](onboarding.md).

**The success haptic** (D157) plays once when the App Store confirms a purchase, a subscription or a restore, from `AppModel.buy` and `restore`, whichever sheet asked: `PurchaseOutcome.succeeded` and `RestoreOutcome.succeeded` (`StoreAnswerTests`). Never on Ask to Buy waiting, a refusal, no answer, an unverified transaction or "No purchase found", and never for a purchase or renewal that arrives on its own (an Ask to Buy approval, another phone, a renewal), which may come at night.

**Which restore page** is `RestoreOutcome` (`StoreAnswerTests`): something StoreKit holds now (Legacy Edition, or Monthly letting nights lock, `StoreReading.found`, never the copy kept from before) is restored even if the sync failed; otherwise "No purchase found" only when the App Store answered, and "The App Store didn't answer" when the sync failed. Closing the App Store's sign-in changes nothing, as closing Apple's payment sheet doesn't (#201).

Every outcome's button sits on the main button's line (#135): the terms are in the scrolling content, and an outcome with one button keeps the restore link's room under it, empty (`LinkRoom`), or Manage subscription in it after Legacy Edition is bought beside Monthly. There is no spinner while the App Store answers: a spinner loops, which design §2.5 never allows; the button dims until Apple's sheet appears (#129).

## Monthly over time

```mermaid
flowchart TD
  read(["Launch (a background relaunch too), foreground, Transaction.updates,<br/>after buying, restoring, Manage subscription and Check again"]) --> store{{"StoreKit: current entitlements and Monthly's latest status"}}
  store -.-> reading{"StoreReading: what does StoreKit say?"}
  reading -->|"subscribed"| active[("trial.subscription: active, until = the period's end, renews")]
  reading -->|"in Apple's billing grace"| grace[("billingGrace, until = the grace's end")]
  reading -->|"billing retry, grace over"| retry[("billingRetry: not entitled")]
  reading -->|"expired (cancelled and run out, not renewed)"| expired[("expired: not entitled")]
  reading -->|"revoked (refunded)"| revoked[("revoked: not entitled, no end kept, so a lock lifts at once (D130)")]
  reading -->|"no answer"| kept[("the copy kept stays: StoreKit not answering ends nothing")]
  reading -->|"no Monthly transaction on this Apple Account"| expired
  active --> wake{"Every reconcile (any process), by trusted time:<br/>now before until + 7 days (subscription.checkGraceDays)?"}
  grace --> wake
  kept --> wake
  wake -->|"yes"| nightsLock["Nights lock as usual; Tonight, Your sleep, the heads-up as for any paid night<br/>render: settings-monthly"]
  wake -->|"no: nothing newer from StoreKit, and it renews"| unchecked[("Subscription.ended = until + 7 days; schedules stopped (D130);<br/>a night begun before it runs to its end (D141)")]
  wake -->|"no: cancelled, so it ended at until, no grace"| expired
  active -.->|"a day before until + 7 days, renewing, notifications allowed"| notice["Notification: 'Open Dusk to check your subscription'<br/>render: none"]
  notice -->|"tap, or any open"| read
  bgRefresh(["Background app refresh, as iOS allows, at most every 12 hours"]) -.-> store
  unchecked --> lapseUnchecked["Tonight: Dusk is off; 'Dusk hasn't been able to check your subscription since Dec 10.'; Check again<br/>render: home-unchecked"]
  lapseUnchecked -->|"Check again (or any launch or foreground)"| read
  grace --> billingNote["Tonight's band, by day only: 'Apple couldn't renew your subscription; Dusk stays on until Dec 20.' Manage subscription<br/>render: home-billing"]
  billingNote -->|"Manage subscription"| manage2{{"Apple's subscription sheet"}}
  retry --> lapseBilling["Tonight: Dusk is off; 'Apple couldn't renew your Monthly subscription.'; Manage subscription<br/>render: home-billing-off"]
  lapseBilling -->|"Manage subscription"| manage2
  manage2 -.->|"closed"| read
  expired --> lapseEnded["Tonight: Dusk is off; 'Your Monthly subscription ended.' (this morning: 'ended this morning.');<br/>Turn Dusk back on over both prices by day<br/>render: home-lapsed"]
  revoked --> lapseEnded
  lapseEnded -->|"Turn Dusk back on"| choice["The purchase sheet: the choice"]
  learned(["The app learns it ended"]) -.-> learnedEnd[("Subscription.ended: now if the kept copy still let nights lock, else its own end or lapse,<br/>never earlier; a night begun on the kept copy runs to its end (D141)")]

  classDef system stroke-dasharray: 5 3
  class store,manage2 system
```

**The morning Monthly lapses** is the free nights' end again (`MonthlyLapseOrderTests`): Off and its one button, no card, no last night's row, no one-time flow; renewed that morning, last night's row comes back.

**Settings** (`PlanSnapshot`, `render: settings`, `settings-monthly`, `settings-both`): the free nights' row (Keep Dusk by day), "Legacy Edition · One payment, no renewal", or "Monthly" with "Renews Jan 15", "Ends Jan 15", "Apple couldn't renew it; on until Dec 20", "Apple couldn't renew it", "Not checked since Dec 1" or "Ended Dec 1" (Keep Dusk by day once over). A subscriber also has "Legacy Edition · $24.99 once ›" by day, which opens the choice with the warning, and "Manage subscription" while Apple may charge for Monthly; with both, "Monthly still renews Jan 15" under it. Restore stays until Legacy Edition is found.

## Doubts
- **A subscriber who never opens Dusk.** The app reads StoreKit at every launch, a relaunch in the background by a region event included, and in a background app refresh as iOS allows; a day before the grace runs out, a notification says opening Dusk checks it. With notifications off and iOS running no refresh, a subscriber without home who doesn't open Dusk for a week past the renewal date finds the night unlocked, opens Dusk, and it's straight back on. The extensions don't ask StoreKit (D163; device row 613, #302).
- **An approved Ask to Buy reaches Dusk only while it runs** (`Transaction.updates`) or at the next launch or foreground. Until then the night stays Off: with the free nights over, no schedule wakes the monitor (D130), so a night can stay unlocked after approval if Dusk isn't opened. Intended (#141): the pending sheet asks the person to come back.
- **A refund while Dusk stays closed** keeps blocking until the next launch or foreground: the extensions read `trial.purchased` and `trial.subscription` from the state file, and only the app asks StoreKit.
- **Setting the clock back** doesn't revive a lapsed Monthly: the latest trusted time seen is kept with it (`Subscription.seen`) until StoreKit gives a fresh status. A clock set far forward across a restart holds it off until the app next reads StoreKit.
- **Turning renewal back on without opening Dusk** after cancelling: Dusk ends at the date it last knew, and opening it turns it straight back on.
- **The free nights after the trial on Your sleep** ("Your free nights"): `sleep-after-trial`.
- **The Off state's name in code:** `home-paused` is the render id for Off after the free nights, and night records call it `dusk.paused` (see `data.md`). Both predate D74's rename; the pause itself is `door` in code.
