# Onboarding to the first night

**What it's for:** the shortest path from a first launch to a first locked night, fitted to the person's sleep (#144). Nine screens: Dusk, the deal (D165), Fit Dusk to your sleep, Your sleep, The time around your sleep, Screen Time, the apps, Is this home?, and Ready. Apple Health is asked for where it's used, on "Fit Dusk to your sleep", and iOS's sheet asks for sleep alone. Location's While Using is asked on the home step, as it opens, and nowhere else in setup (D153); Always comes later, from Tonight's location note. No notification prompt; the heads-up is offered after the first night ([heads-up.md](heads-up.md)).

**Words:** each step one idea, a title that says it, and at most one short sentence (D152). What isn't needed to decide on a step lives in Settings › How it works, Settings › Sleep, Settings' Apple Health row, the purchase sheet or Tonight.

**Implements:** D165 (Dusk, the deal, and who goes where), #144 (the steps, Health, the buffers before and after sleep), D152 (the words), D153 (home in setup, amending D71's "home after the first night"), D133 (the purchase pages over the deal, kept progress, the category line, Ready's footnote), D68 and D71 (the shortest path; reversed in part by #144: Health is now asked here, not after night 1), D76 and D83 (the buffer before sleep grows weekly; #144 extends the rule to the buffer after waking and gives each its own target), D78 and D82 (the free nights' start follows the Keychain and the Apple ID), D50 (setup promises only what this phone has left), D74 (the words).

**Code:** `TollFeatures/Setup/SetupFlow.swift` (Dusk, `WelcomeView`), `Setup/DealView.swift` (the deal, with `PlanOptions`, `PurchaseTerms` and `MonthlyStaysOnNote` from `Purchase/`), `Purchase/PurchaseSheet.swift` on its page over the deal, `SetupModel.swift`, TollCore's `SetupEntry` (who goes where, D165), `PurchaseChoice`, `SetupDraft` and `SetupDraftFile` (kept progress), `PurchasePage`, `Copy+Deal`, TollData's `TrialClock.reading`, `FitDraft.swift`, `FitView.swift`, `SleepTimesView.swift`, `AroundView.swift`, `ScreenTimeView.swift`, `BlocklistView.swift`, `HomeStepView.swift` and `HomeMap.swift` (with `SetHomeModel`), `ReadyView.swift`, `NightPictureView.swift`, `SkySetupPage.swift` (Welcome and Ready on Tonight's sky, D156), TollCore's `TonightSky.welcome` and `TonightSky.ready`, TollUI's `HorizonMark`; TollCore's `HomeAnswer`; `AppModel+Health.swift` and TollData's `SleepSource` (Health); TollCore's `SleepNight`, `SleepEstimate`, `BufferSuggestion` and `Fit`; `AppModel.finishSetup`; `Engine.apply(.finishSetup)`; `RootView` decides between setup and the tabs.

```mermaid
flowchart TD
  launch(["Dusk opens"]) --> setupDone{"state.json has setupFinishedAt?"}
  setupDone -->|"yes"| tabs(["Tonight, see tonight.md"])
  setupDone -->|"no: a new install, or a state file that could not be read (data.md)"| dusk["1 · Dusk, on Tonight's evening sky: Horizon and the name Dusk (D156, D165); Your nights, phone-free.<br/>'The apps that keep you up stop opening at night.'<br/>Get started, or Continue for someone coming back (SetupEntry.returning)<br/>render: welcome, welcome-running, welcome-bought"]
  dusk -->|"Get started / Continue: the Keychain read again"| entry{"SetupEntry (D165), in this order"}
  entry -->|"setup-draft.json kept (SetupDraft, D133)"| resume(["The step it was left on, every choice back, Back as before;<br/>short of hours that can't lock (Your sleep), Screen Time off (its step),<br/>apps that can't be read back (the apps)"])
  entry -->|"Legacy Edition, or Monthly letting nights lock"| fit
  entry -->|"free nights started on this phone or Apple ID, still running<br/>(an unreadable copy counts from when it was written)"| fit
  entry -->|"free nights used, nothing paid"| dealUsed["2 · The deal, used: Dusk is paid · 'Your free nights are used.' · 'Nothing is locked until you buy Dusk or subscribe.'<br/>the choice, the terms, Terms of Use ↗, Privacy Policy ↗<br/>Set up Dusk · Subscribe (or Buy Legacy Edition) · Restore purchase<br/>render: deal-used"]
  entry -->|"nothing on record (or the Keychain didn't answer);<br/>a Monthly that ended; StoreKit not answered yet"| deal["2 · The deal: Dusk is paid · 'Your first 7 nights are free.' over seven empty segments ·<br/>'When they end, nothing is charged and Dusk turns off until you choose.'<br/>the choice as the purchase sheet draws it (PurchaseChoice): Monthly first and chosen (D164), then Legacy Edition, at StoreKit's prices<br/>('One purchase', 'Renews each month' until it answers); the subscription's terms, Terms of Use ↗, Privacy Policy ↗<br/>Start my 7 free nights · Subscribe (or Buy Legacy Edition, by the option chosen) · Restore purchase<br/>render: deal, deal-no-price"]

  deal -->|"an option: the tick and the edge move to it, nothing moves"| deal
  deal -->|"Terms of Use, Privacy Policy"| web{{"Safari: Apple's licence agreement, Dusk's privacy page"}}
  deal -->|"Subscribe / Buy Legacy Edition: the option chosen"| buy{{"App Store purchase sheet"}}
  dealUsed -->|"Subscribe / Buy Legacy Edition"| buy
  buy -.->|"bought or subscribed: state.json trial.purchased or trial.subscription;<br/>the deal leaves the screens behind it, so Back goes to Dusk"| fit
  buy -.->|"closed: the deal stays"| deal
  buy -.->|"Ask to Buy, refused, no answer, or unconfirmed"| buyPage["The purchase sheet on that page, over the deal: Waiting for approval (OK; its line by the deal, fresh or used),<br/>didn't go through or didn't answer (Try again, Not now), couldn't be confirmed (Restore purchase, Not now)<br/>render: deal-buy-pending, deal-buy-unanswered"]
  buyPage -->|"closed, OK, Not now; or bought or found on Try again or Restore"| fit
  deal -->|"Restore purchase"| restore{{"App Store sync<br/>(may ask for the Apple Account)"}}
  dealUsed -->|"Restore purchase"| restore
  restore -.->|"found"| fit
  restore -.->|"none found"| restoreNone["No purchase found<br/>render: none"]
  restoreNone -->|"OK"| deal
  restore -.->|"no answer"| restoreUnanswered["The App Store didn't answer: Try again, Not now<br/>render: settings-restore-unanswered (the same sheet)"]
  restoreUnanswered -->|"Not now"| deal
  deal -.->|"paid by any route while it shows (StoreKit answering late)"| fit

  deal -->|"Start my 7 free nights"| fit
  dealUsed -->|"Set up Dusk"| fit

  fit["3 · Fit Dusk to your sleep: 'Your sleep in Apple Health suggests your hours, and stays on this iPhone.';<br/>Health's tile → the moon<br/>render: fit"]
  fit -->|"Use Apple Health"| hk{{"iOS: Health access sheet (read: Sleep only)"}}
  hk -.->|"answered, either way"| enough{"At least 7 nights in the last 28 days?<br/>(SleepEstimate; iOS never says if reading was refused)"}
  enough -->|"yes"| found["4 · Your sleep: 'You usually sleep 11:20 pm – 7:10 am',<br/>moon to sun, both ends on their rows; 'From your last 28 nights in Apple Health.'<br/>render: setup-sleep-found"]
  enough -->|"yes, Fri and Sat differ by 45 min or more"| foundWeekends["Your sleep: weeknights, and Fri and Sat nights apart<br/>render: setup-sleep-weekends"]
  enough -->|"no: too few nights, or refused"| askHealth["4 · Your sleep: When do you sleep?, and 'Apple Health has too few recent nights, so your best guess is fine.'<br/>render: setup-sleep-none"]
  askHealth -->|"Continue"| around
  fit -->|"Set my hours myself"| ask["4 · Your sleep: 'When do you sleep?'<br/>the same rows; Different on weekends; 'Your best guess is fine.'<br/>render: setup-sleep-ask"]
  found -->|"Continue"| around
  foundWeekends -->|"Continue"| around
  ask -->|"Continue (off while the hours are invalid)"| around

  around["5 · Apps lock around your sleep: 'Recommended to start, and you can change either.';<br/>the night drawn lock → sleep → open, the lock's ends marked with their times;<br/>two rows: Before sleep · 30 min tonight, growing to 60 ›, After waking · 15 min tonight, growing to 30 ›<br/>render: setup-around"]
  around -->|"a row"| bufferSheet["That side's sheet: Tonight (minutes), Grows to (minutes), None; Done<br/>render: setup-around-before"]
  bufferSheet -->|"Done: the picture and the row show the change"| around
  around -.->|"after waking set to None"| aroundOff["The same with no time after waking: None<br/>render: setup-around-off"]
  around -->|"Continue"| screenTime
  aroundOff -->|"Continue"| screenTime

  screenTime["6 · Allow Screen Time: 'Dusk can't see which apps you use, or for how long.';<br/>the row: Screen Time, To lock apps at night<br/>render: screen-time"]
  screenTime -->|"Allow"| fcPrompt{{"iOS: Family Controls prompt"}}
  fcPrompt -.->|"allowed"| stAllowed["Screen Time: tick badge<br/>render: screen-time-allowed"]
  fcPrompt -.->|"not allowed"| stDenied["Screen Time: warning badge, Off, and 'Try again, or turn it on in Settings › Screen Time.'; no skip<br/>render: screen-time-denied"]
  stDenied -->|"Try again"| fcPrompt
  stAllowed -->|"Continue"| apps

  apps["7 · What keeps you up?; 'Leave out anything you need at night, like maps, rides or an authenticator.' under the title;<br/>the apps, Choose apps<br/>render: blocklist"]
  apps -->|"Choose apps / Choose more"| picker{{"Apple's apps picker"}}
  picker -.->|"picked"| appsCheck{"At least one app, site or category,<br/>and at most 40 apps and sites?"}
  appsCheck -->|"no"| apps
  appsCheck -->|"yes: Continue"| homeStep

  homeStep["8 · Is this home?: 'Dusk keeps only this spot, and only on this iPhone.';<br/>the map with home where the phone is, Your current location (Move), Small · Medium · Large<br/>Yes, this is home · Skip · Not home right now<br/>render: setup-home"]
  homeStep -.->|"location not asked yet: as the step opens"| wiuPrompt{{"iOS: While Using prompt, under the title and its line"}}
  wiuPrompt -.->|"allowed: a fix within a third of the radius"| homeStep
  wiuPrompt -.->|"refused, or Precise off"| homeOff["Is this home?: 'Location is off, so apps lock at your set times wherever you are.' Continue<br/>render: setup-home-off"]
  homeOff -->|"Continue: as Not home right now"| ready
  homeStep -->|"Yes, this is home: HomeAnswer.here, in memory only"| ready
  homeStep -->|"Not home right now: nothing kept; Tonight's home card after the first night"| ready
  homeStep -->|"Skip: nothing kept; the home card put away at Done"| ready

  ready["9 · You're set, on the sky Tonight opens with (D156): Apps lock at 10:50 pm tonight.<br/>the night drawn across it: lock 10:50 pm, sleep 11:20 pm – 7:10 am, open 7:25 am<br/>(at accessibility sizes, the three as lines under it);<br/>the free nights, tonight's ringed on a fresh start;<br/>'Free until the morning of …, then $24.99 once, or $4.99 a month.'<br/>render: ready, ready-health"]
  ready -->|"Done (no Back): Tonight at once, on the same sky (D156)<br/>render: ready-done, motion ready-finishing"| begin[("Keychain: the free nights' start, this phone and iCloud<br/>state.json: the night's block (at Home if confirmed, else no place), Home's one point and radius,<br/>gap and after growing from their starts to their targets, health, setupFinishedAt; Skip: dismissedCards gets home;<br/>setup-draft.json removed")]
  begin --> inLock{"Inside tonight's lock already?"}
  inLock -->|"no"| evening["Tonight: Apps lock at, 30 min before sleep; the strip: before · sleep · after<br/>render: home-anywhere"]
  inLock -->|"yes"| locked["Tonight: Apps locked until<br/>render: home-blocked-anywhere"]
  evening -.->|"lock time: the monitor wakes"| locked
  locked -.->|"the lock ends, after the buffer after waking"| morningAfter["Tonight: last night's card; the home card once it is put away<br/>render: home-morning-card"]
  morningAfter --> later(["Offers after the first night: set-home.md (unless home was set or skipped), heads-up.md"])
  begin -.->|"home set, location While Using"| alwaysNote["Tonight: the location note, Choose Always (iOS asks once; not while anything is locked), then Change in Settings<br/>render: home-location"]

  classDef system stroke-dasharray: 5 3
  class buy,restore,web,hk,fcPrompt,picker,wiuPrompt system
```

Going Back from any step keeps what was chosen. Nothing reaches the state file before Ready's Done, so nothing arms; the step and the choices so far are kept in `setup-draft.json` in the app's own folder (never the App Group) on each step and after the apps are picked, so a closed app goes back where it was from Dusk's Continue (D133, D165). Home's answer is never written there: a draft past the home step reopens on it, and the map finds where the phone is again (D153), so no coordinate is written before Done. Health's answer, the times and both buffers live in `FitDraft` while on screen.

## Doubts
- **The deal's restore has no render of its own;** it opens the same `RestoreSheet` as `settings-restore-unanswered`. The option's button's other answers are `deal-buy-pending` and `deal-buy-unanswered`, the purchase sheet's own pages over the deal (D133, D165). Kept progress opens on Dusk with Continue rather than straight on its step (D165): one tap more, so setup always starts in the same place.
- **The used deal has no date:** before setup only the hours chosen so far are known, so the day the free nights ended could be wrong; they may read as used a little early, never late (D165).
- **The Keychain not answering** (both copies unknown) reads as nothing on record: Get started and the fresh deal. Done then writes nothing over either copy, and the next settle brings any earlier start into the state (#140, D78). It shouldn't happen in the foreground after the first unlock and can't be made on demand, so `SetupEntryTests` covers it.
- **The deal's buy link is the option chosen's own button** ("Subscribe" or "Buy Legacy Edition"), so it says what it does. The purchase sheet's line beside its button is left out here: on the iPhone SE the options and the pinned terms already meet, and the terms right above say the same in full (D165).
- **Fit Dusk to your sleep has two buttons** on the screen before Health's prompt, "Use Apple Health" and "Set my hours myself". Whether that counts as a skip beside a pre-permission screen is the founders' to say (D133).
- **Finishing setup inside tonight's lock** locks at once ("From now until …"); choosing tomorrow instead waits for the founders (D133).
- **Health refused looks like Health with no nights.** iOS doesn't say which; both lead to the asking screen, which is what #144 asks for. A person who refused can't be told how to allow it without guessing.
- **"Use Apple Health" waits on iOS's sheet and the read, with the button disabled and nothing moving** (design §2.5 has no spinner). On a phone with years of sleep the read is a few hundred samples, so the wait should be short; it isn't measured.
- **The buffers are a baseline, not fitted.** Everyone is offered 30 before sleep growing to 60, and 15 after waking growing to 30 (`BufferSuggestion`, TollConfig `suggestion`). Health fits the hours only: it can't say how long a person takes to fall asleep, and how much nights vary needs weeks more data. A new person has no weeks, so onboarding always offers the baseline; #145's fitted targets reach people through the one-time flow ([once-fit-sleep.md](once-fit-sleep.md)).
- **Most people without a watch land on the asking screen.** An iPhone alone has written no sleep to Health since iOS 18; only a worn tracker or manual entries do.
- **A night that is on at Done:** `ready` covers the title ("From now until 7:25 am"), and `home-blocked-anywhere` Tonight locked with home not set (#141).
- **An unreadable state file sends a set-up phone back here.** See `data.md`.
- **The home step asks for While Using as it opens** (D153), where the sheet's map asks from "Find my location" (D133). The founder asked for the step with the location already filled in and one tap to keep it; a button first would make it two. The prompt sits under the step's title and its one line, which says only this spot is kept and only on this iPhone, and the prompt carries iOS's purpose string, which says what location is for; so D133's worry (the prompt over the privacy line) doesn't arise. Checked on a device in row 511.
- **Not home right now and Skip** differ only later: Not home right now leaves Tonight's home card to offer it after the first night (D71), Skip puts it away and Settings keeps "Only when I'm home". With location off, Continue is Not home right now.
- **Dusk and Ready are on Tonight's sky** (D156): Dusk on the evening at any hour, Ready on the sky of the hour that Tonight opens with, so Done, which swaps at once, changes only the words on it. The launch screen stays the plain page, so the first frame is the page and Dusk's sky comes with Dusk. The deal is on the plain page, as every step between them. Increase Contrast and Reduce Transparency leave both on the plain page, as Tonight.
- **Ready says nothing about home.** With only While Using, the night keeps its set times (D37), so "if you're home" wouldn't be true yet; Tonight's location note says it and asks for Always.
