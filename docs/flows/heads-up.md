# The heads-up before the night

**What it's for:** one quiet local notification 20 minutes before the apps lock, so the lock never comes as a surprise. It is Dusk's only notification besides Dawn's reminder at bed (D123), and like the reminder it comes only when the person turned it on (D132): iOS allowing Dusk's notifications, for the reminder say, is not enough. It's offered after the first night, from Tonight's card or Settings, never in onboarding.

**Implements:** D135 (a night whose lock moved says by how much), D68 and D72 (one heads-up, asked after the first night, Settings can switch it off), D83 (it comes 20 minutes before the lock, not before bed), #127 (Monday's change moves it with Dusk closed), D65 (banners only: no sound, no badge), D132 (only when chosen, at most one a night, none while away from home).

**Code:** `TollCore/App/HeadsUp.swift` (who gets one and when), `HeadsUp+Once.swift` (the choice, settling a file from before D132, once a night, away), `TonightCard.headsUp`, `TollFeatures/App/AppModel+HeadsUp.swift`, `Settings/HeadsUpRow.swift`, `TollData/Notifications/NotificationAdapter.swift` (asks iOS), `TollScreenTime/HeadsUpNotifications.swift` (hands iOS the plan, from the app and the monitor), `TollCore/App/WeekTurn.swift`.

```mermaid
flowchart TD
  older(["A file from before D132: the heads-up was on by default"]) -.->|"migration: on or missing becomes unsettled; off stays off"| unsettled[("state.json: headsUp unsettled")]
  unsettled -.->|"the app reads iOS's answer: at launch, a background launch included, and every foreground"| settle{"iOS asked, and Dawn's reminder off?"}
  settle -->|"yes: the person turned it on"| settledOn[("state.json: headsUp on")]
  settle -->|"no: never answered, or only the reminder asked"| settledOff[("state.json: headsUp off")]
  settledOn --> plan
  settledOff --> plan
  firstNight(["A night has ended since setup"]) --> cardCheck{"Tonight's band: no problem, free nights not over, nothing blocking,<br/>more than an hour before the lock, no gap card, flow or home card first,<br/>heads-up off and never answered (whatever iOS says), card not put away?"}
  cardCheck -->|"yes"| card["Tonight: A heads-up before your night? with a bell and the time it would come<br/>render: home-heads-up"]
  cardCheck -->|"no"| noCard(["No card; Settings still has the switch"])
  card -->|"Not now: final"| putAway[("state.json: dismissedCards gets headsUp; headsUp stays off")]
  putAway --> notNowNote["In the card's place: gear · You can find it in Settings later.<br/>fades on its own (D137, tonight.md)<br/>render: home-not-now"]
  card -->|"Turn on"| switchOn[("state.json: headsUp on, dismissedCards gets headsUp")]
  card -.->|"Turn on, once iOS has answered"| answer{"iOS allows it?"}
  answer -->|"yes"| answerOn["In the card's place, once: Heads-up on, the time it comes; no button<br/>render: home-heads-up-on"]
  answer -->|"no"| answerOff["In the card's place: Notifications are off for Dusk, Open Settings, Turn off<br/>render: home-heads-up-denied"]
  answerOff -->|"Open Settings"| iosSettings
  answerOn -->|"after band.fadeSeconds (6 s) it fades; with VoiceOver, once Tonight is left; or the app goes to the background (D137)"| gone(["Gone for good: it's held in memory only"])
  answerOff -->|"Turn off"| switchOff
  revoked(["Later: the heads-up on, notifications turned off in iOS Settings (D133)"]) -.->|"at a calm time on Tonight"| revokedCard["The same card: Open Settings, Turn off<br/>render: home-heads-up-refused"]
  revokedCard -->|"Open Settings"| iosSettings
  revokedCard -->|"Turn off"| switchOff

  settingsRow["Settings: Heads-up switch<br/>render: settings"]
  settingsRow -->|"switch on"| switchOn
  settingsRow -->|"switch off"| switchOff[("state.json: headsUp off, dismissedCards gets headsUp")]
  deniedRow["Settings: Heads-up, Off in iOS Settings<br/>render: settings-heads-up-denied"]
  deniedRow -->|"Open Settings"| iosSettings{{"iOS Settings: Dusk › Notifications"}}

  switchOn --> asked{"iOS asked before?"}
  asked -->|"no"| prompt{{"iOS: notifications prompt (alerts only)"}}
  asked -->|"yes"| plan
  prompt -.->|"Allow or Don't Allow"| plan
  switchOff --> plan
  iosSettings -.->|"back in Dusk: foreground reads the answer"| plan
  region(["Region event: left or reached home, Dusk relaunched in the background if closed"]) -.-> plan

  plan{"Chosen, iOS allows, and not away while the night waits for home (the lock's own rule)?<br/>Then for each of the next 7 nights: set up, the night's block on,<br/>Screen Time allowed, free or bought that night, Dusk not turned off then (D141),<br/>its heads-up time still ahead, and no heads-up time for that night passed already?"}
  plan -->|"those nights"| pending{{"iOS pending notifications: all replaced<br/>headsUp-epoch, 20 min before each lock, with Dawn's dawn-epoch reminders at bed (dawn.md)"}}
  plan -->|"none"| cleared{{"iOS pending notifications: all removed"}}
  turn(["Monday's turn: the monitor's wake at 12:01 changed a buffer (#127)"]) -.-> turnPlan{"Chosen, and iOS allows notifications?"}
  turnPlan -->|"yes: the same plan, from the monitor, Dawn's reminders with it"| pending
  turnPlan -->|"no"| turnNothing(["Nothing handed to iOS"])
  pending -.->|"20 min before the lock"| banner{{"Banner: Apps lock in 20 min, with the night's hours;<br/>on a night whose lock moved from the night before: … · 45 min before sleep, was 30 (D135)"}}
  banner -->|"tap"| tonight["Tonight: Apps lock at …<br/>render: home-evening"]

  classDef system stroke-dasharray: 5 3
  class prompt,iosSettings,pending,cleared,banner system
```

**Once a night (D132).** Every reconcile, in the app or an extension, writes the next heads-up's time and night as the state plans it (`runtime.nextHeadsUp`), sent or not. Once that time has passed, the night is kept as warned (`runtime.headsUpNight`), and no plan gives it another, though its lock moves later afterwards (Monday's "Keep 15", an hours edit or a buffer change before the lock). A plan made from a file without a reconcile (the app's 20-second refresh) counts a mark whose time has passed the same way.

**The skips' notice (D146)** is a third, never asked for: with notifications allowed, in the free nights, while Dusk is off past its seventh skipped night, one banner at noon on the day they run out, "Dusk is still off" / "From tonight, nights off use your free nights. N left." It rides in the same plan (`skips-` prefix), the monitor's Monday replan included, and once its time has passed it's kept as said (`trial.warned`).

**Dawn's reminder (D123)** is the second notification, switched on in Settings › Dawn: its plan (`DawnReminder`) goes to iOS with this one, under its own prefix, since handing iOS a plan replaces everything pending; a tap on it opens Dawn's start sheet ([dawn.md](dawn.md)).

**When the plan is handed to iOS again:** on Monday, by the monitor at the week's turn when a buffer changed, so that night's heads-up moves with the lock while Dusk stays closed (#127); after every command the app sends, a region event's included (with Always, iOS relaunches a closed Dusk for it, and the launch reads iOS's answer so the plan can go); at launch and on every foreground (the plan is forgotten first, so it always goes again), but for the foreground within seconds of a launch, which the launch's plan covers (D158), and when the app's 20-second refresh sees a state the monitor wrote (a held edit applied at the end of a night). Only a plan that differs from the last one is handed over.

## Doubts
- **Settling a file from before D132** can't tell every case apart. Someone who turned on Dawn's reminder (iOS asked for it) and later turned the reminder off reads as having chosen the heads-up, and keeps it, as they had it before the update. Someone who chose both reads as not having chosen it, and Tonight offers it again.
- **An errand in the evening:** away at the heads-up's time and back before the lock, the night locks without a heads-up, since one is never sent late.
- **A missed arrival event** leaves the heads-up off with the lock, since both follow the same presence; the next foreground plans again.
- **Unsent heads-ups count for once a night:** with it off, a heads-up time that passed still marks the night, so turning it on after that time, with a later lock, gives that night none.
- **A heads-up already handed to iOS still arrives** if Screen Time is switched off, the night's block is switched off by another route, or a refund lands while Dusk stays closed: the extensions can't schedule (D72's open point).
- **The monitor's plan needs iOS's answer within 2 seconds** (`HeadsUpNotifications.replaceIfAllowed`); if iOS is slower, the old plan stays and Monday's heads-up comes at last week's time. A device row checks it.
- **The card's time** comes from `HeadsUp.nights(...).first`, which skips a night whose heads-up time has passed. The card never shows in the hour before the lock (Tonight's band), so it names tonight's whenever it shows on a day with a night.
