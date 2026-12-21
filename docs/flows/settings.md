# Settings

**What it's for:** is everything working, the few choices Dusk has, and help. Pushed from Tonight's gear; Back returns to Tonight. Rows that leave the app carry the leave glyph; rows that only report have no chevron. Each check under "Is everything working?" leads with the tile of what it checks (Screen Time's hourglass, location, home or anywhere, sleep's moon, the heads-up's bell, last night's lock), and its state is a glyph and a word, so the card reads without its words (#79).

**Implements:** D147 (Keep a copy of your nights, in the App card), D141 (Turn Dusk off, in the App card), D36 (dark first, switchable), #45 and D48 (Screen Time off is a button here), D68 and D72 (the heads-up switch, and iOS Settings after a denial), D71 and D84 (Only when I'm home, the one home picker; held changes say when they apply), D83 and D85 (Before bed held the gap and the helpers; #144 makes it Settings › Sleep, with sleep and both buffers), D84 ("Last night · Mon 10:30 pm – 7:00 am", "Purchase restored.", the version line), D62 (the night records can be shared from the activity log), D65 and #171 (personal timing's switch in Settings › Sleep, needing Health), D134 (Sleep help), D135 (the week's row, Grows to at most 60, the switch needing Health's sleep).

**Code:** `TollFeatures/Settings/SettingsView.swift`, `TurnOffRow.swift` (`TurnOffRow`, `TurnOffSheet`; the rule is `TollCore/App/TurnOffRules.swift`), `KeepNightsRow.swift` (the rule is `TollCore/Persist/LedgerSwitch.swift`; `App/AppModel+KeepNights.swift`, `TollData`'s `NightLedgerStore`), `SettingsParts.swift` (`HowItWorks`, `HelpSheet`, `AppearancePicker`), `HeadsUpRow.swift`, `BeforeBedRow.swift` (`SleepRow`, `SleepSettingsView`, `BufferChoiceCard`), `TimingRow.swift` (`TimingSetting` in TollCore), `TransitionLogView.swift`; `Dawn/DawnSettings.swift` (`DawnRow`, `DawnSettingsView`), `Dawn/DawnPreview.swift` (D123); `App/Appearance.swift`; `RootView.HomeDestination`.

```mermaid
flowchart TD
  tonight["Tonight<br/>render: home-evening"] -->|"gear"| settings["Settings<br/>render: settings"]

  settings --> stRow{"Screen Time allowed?"}
  stRow -->|"yes"| stOn(["Screen Time · To lock apps at night · On (reports only; each permission row says what it's for, D140)"])
  stRow -->|"no"| stOffRow["Screen Time · Off, Turn on<br/>render: settings-screen-time-off"]
  stOffRow -->|"Turn on"| fcPrompt{{"iOS: Family Controls prompt"}}
  fcPrompt -.->|"still not allowed"| iosSettingsSt{{"iOS Settings"}}

  settings --> locRow{"Home set and location short of Always?"}
  locRow -->|"yes"| locLeaves["Location · While Using, leaves for iOS Settings<br/>render: settings-while-using"]
  locLeaves -->|"tap"| iosSettingsLoc{{"iOS Settings: Dusk › Location"}}
  locRow -->|"no"| locReport(["Location · So your night starts when you're home · Always, While Using, Approximate or Off (reports only)"])
  settings --> healthRow(["Apple Health · Sleep only, read and never written · On or Off as chosen (reports only, D140)<br/>render: settings"])

  settings -->|"Only when I'm home · On, Off, or On/Off from 7:00 am"| setHome["The home map sheet, see set-home.md<br/>render: set-home-set, or set-home from settings-anywhere"]
  settings -->|"Sleep · 10:30 pm – 7:00 am · 30 min before · 15 min after"| sleepScreen["Sleep (pushed): the night drawn lock · sleep · open;<br/>Fall asleep and Wake up, Different on weekends (Fri and Sat nights, whichever side of midnight sleep starts, D151);<br/>a row each for Before sleep and After waking, each opening its sheet (render: settings-sleep-after): Grows over time (Grows to at most 60), Fixed or None, and only the minutes it needs;<br/>the week's row when there's something to say (D135): This week, apps lock … min before sleep · the week's nights · why · Can grow to … from Mon …, if this week has few pauses;<br/>Something to do before sleep, the breathing tone's length;<br/>Learn what helps your sleep (personal timing, #171);<br/>the tab bar hides and Save is pinned in its place, as in the block editor (#186)<br/>render: settings-sleep"]
  sleepScreen --> timingRow{"Health chosen?"}
  timingRow -->|"no"| timingHealth["Learn what helps your sleep · Needs your sleep from Apple Health · Use Apple Health<br/>render: settings-sleep"]
  timingHealth -->|"Use Apple Health"| hkTiming{{"iOS: Health access sheet (read: Sleep only)"}}
  hkTiming -.->|"health true whatever iOS answers; the switch turns on, not saved yet, if Health brought the nights"| timingSleep
  timingRow -->|"yes"| timingSleep{"Off, and Health's sleep on fewer than 5 of the last 14 nights (D135)?"}
  timingSleep -->|"yes"| timingNeedsSleep["Learn what helps your sleep · Needs sleep in Apple Health on 5 of the last 14 nights. A watch adds it.<br/>No switch<br/>render: none"]
  timingSleep -->|"no"| timingSwitch["Switch · Some weeks, up to 30 min earlier or later. It's slow, and may find nothing.;<br/>on and saved: This week: 30 min earlier, or your own time<br/>render: settings-sleep-timing-off, settings-sleep-timing-on"]
  sleepScreen -->|"Back"| settings
  sleepScreen -->|"Save"| sleepSaved[("state.json in one change: the night's hours (.saveBlock), .buffer before and after, .helpers;<br/>hours and minutes held while the night is on (B-3), targets and helpers at once;<br/>then .timing if the switch moved: off gives the next night back to the person's own time, on draws this week's start (before-bed.md)")]
  sleepSaved --> settings
  settings --> headsUpRow{"iOS said no to notifications?"}
  headsUpRow -->|"no"| headsUpSwitch["Heads-up switch: arrives 20 min before the lock<br/>render: settings"]
  headsUpRow -->|"yes"| headsUpDenied["Heads-up · Off in iOS Settings, Open Settings<br/>render: settings-heads-up-denied"]
  headsUpSwitch -->|"switch, see heads-up.md"| headsUpFlow(["heads-up.md"])
  headsUpDenied -->|"Open Settings"| iosSettingsN{{"iOS Settings: Dusk › Notifications"}}
  settings -->|"Dawn · On, Off, or Not on this iPhone (D123)"| dawnScreen["Dawn (pushed): what it does; the switch, Remind me at bed with its time, See it;<br/>on an LCD iPhone only why it's off; the tab bar hides, as in Sleep (#207); see dawn.md<br/>render: settings-dawn, settings-dawn-lcd"]
  dawnScreen -->|"See it"| dawnPreview["The light in 15 seconds, full screen, then back<br/>render: dawn-preview"]
  settings --> lastNight(["Last night · Mon 10:30 pm – 7:00 am, or Not yet (reports only)"])

  settings --> turnOffRow{"Turn Dusk off (D141): set up, and free nights left or bought?"}
  turnOffRow -->|"no"| turnOffHidden(["No row: after the free nights Dusk is off already"])
  turnOffRow -->|"yes, and the state holds a block on (a pause included; by the anchored time, so a clock set forward doesn't change it)"| turnOffLocked(["Turn Dusk off · You can turn Dusk off after 7:15 am (reports only, never a way out of the lock)<br/>render: settings-turn-off-locked"])
  turnOffRow -->|"yes, nothing locked"| turnOffSheet["Turn Dusk off sheet: nothing locks, no heads-up or Dawn, blocks, pauses and settings kept;<br/>in the free nights, for the length ticked, "Up to N nights while it's off don't count…", or past them "N more nights off don't count. After that, nights off use your free nights." (D146, render: settings-turn-off-skips); Tonight · Back on tomorrow at 7:15 am,<br/>A week · Back on … , Until I turn it on; Turn off, Cancel<br/>render: settings-turn-off"]
  turnOffSheet -->|"Turn off"| turnOffCmd[(".turnOff(length): refused if something locked since; offs in state.json (schema 11)")]
  turnOffRow -->|"yes, off"| turnOffOn["Dusk is off · Back on … or Until you turn it on · Turn on<br/>render: none"]
  turnOffOn -->|"Turn on"| turnOnCmd[(".turnOn: at once")]
  settings -->|"Appearance: Dark is the default; Dark, Light, Match phone"| appearance[("UserDefaults: appearance (this phone)")]
  settings --> bought{"What the person has (PlanSnapshot, D163)"}
  bought -->|"nothing paid for"| freeNights["Free nights · Night 5 of 7, and Keep Dusk;<br/>no Keep Dusk while anything blocks or in the night's lock hours (D133)<br/>render: settings"]
  freeNights -->|"Keep Dusk"| purchase["The purchase sheet: Legacy Edition or Monthly, see purchase.md<br/>render: purchase"]
  bought -->|"Legacy Edition"| purchased(["Legacy Edition · One payment, no renewal (reports only)"])
  bought -->|"Monthly"| monthlyRow["Monthly · Renews Jan 15, Ends Jan 15, Apple couldn't renew it (; on until Dec 20),<br/>Not checked since Dec 1, or Ended Dec 1 with Keep Dusk by day<br/>render: settings-monthly"]
  monthlyRow -->|"Keep Dusk, once it ended"| purchase
  monthlyRow -.->|"Apple may still charge, by day"| legacyRow["Legacy Edition · $24.99 once ›<br/>render: settings-monthly"]
  legacyRow -->|"tap"| purchase
  monthlyRow -.->|"Apple may still charge, or it's on"| manageRow["Manage subscription (beside Legacy Edition: Monthly still renews Jan 15)<br/>render: settings-monthly, settings-both"]
  purchased -.->|"Monthly still renewing"| manageRow
  manageRow -->|"tap"| manageSheet{{"Apple's subscription sheet; StoreKit read again as it closes"}}
  settings --> keepRead{"Keep a copy of your nights (D147): the Keychain answered?"}
  keepRead -->|"not yet"| keepHidden(["No row"])
  keepRead -->|"on (the default)"| keepOn["Keep a copy of your nights, on · In your iCloud Keychain, for a reinstall or a new iPhone. Not your sleep from Health<br/>render: settings (scroll down)"]
  keepRead -->|"off"| keepOff["Keep a copy of your nights, off · Only on this iPhone, and deleted with Dusk<br/>render: settings-keep-nights-off (scroll down)"]
  keepOn -->|"switch off"| keepStop[("Keychain nights.keep: 0+ on this phone, then 0 in iCloud, the mark cleared once iCloud has it;<br/>every nights.year item erased from both; nothing written or brought back while off;<br/>another iPhone erases its own when Dusk next opens there")]
  keepOff -->|"switch on"| keepStart[("Keychain nights.keep: 1+ on this phone, then 1 in iCloud, the mark cleared once iCloud has it;<br/>the recording now starts a fresh copy from this phone's night log")]
  settings -->|"Restore purchase (gone once Legacy Edition is found)"| restore(["See purchase.md: Purchase restored. or Monthly restored., No purchase found, or The App Store didn't answer"])

  settings -->|"What stays open at night · Calls, alarms and apps you didn't choose"| staysOpen["What stays open sheet: calls, alarms and Emergency SOS at any hour; apps not chosen stay open;<br/>each block's apps kept open inside its categories, in iOS's rows, or how to keep one; Done (D140)<br/>render: settings-stays-open"]
  settings -->|"How it works"| how["How it works sheet: the night, home, the buffers' weekly rule (#127), the pause, other blocks, what a locked app shows and that the first nights may be harder (D152);<br/>every number from the config (#52); Done<br/>render: settings-how-it-works"]
  settings -->|"Sleep help"| sleepHelp["Sleep help sheet: Dusk isn't a treatment for insomnia or any other sleep disorder;<br/>a doctor and CBT-I if trouble sleeping keeps coming back; awake in bed, get up in dim light<br/>and go back when sleepy; Done (D134)<br/>render: settings-sleep-help"]
  settings -->|"Privacy (when a link is set)"| privacy{{"Safari: the privacy page"}}
  settings -->|"Contact (when an address is set)"| mail{{"Mail"}}
  settings -->|"Activity log · test builds only"| log["Activity log: version, Share night records, every transition,<br/>and each purchase or restore that didn't finish, in StoreKit's words<br/>render: settings-log"]
  log -->|"Share night records"| shareSheet{{"iOS share sheet: nights.jsonl"}}

  classDef system stroke-dasharray: 5 3
  class fcPrompt,iosSettingsSt,iosSettingsLoc,iosSettingsN,privacy,mail,shareSheet,hkTiming system
```

In Settings › Sleep, each buffer's sheet marks its default under "Grows over time": "Default: 30 min, growing to 60" before sleep, 15 to 30 after waking (D140); its rows read times in full, "10:30 pm – 7:00 am".

## Doubts
- **Apple Health's row only reports** what was chosen: iOS never says whether reading was allowed (D133), and its own Health app is where the access is changed, which no link reaches.
- **Screen Time off in Settings and the activity log:** `settings-screen-time-off`, `settings-log` (#141).
- **The Location row with home not set** only reports, even when location is off; there's nothing for location to do until home is set (D68). Matches the code.
- **The activity log** is labelled "testing only" and kept "until the founders remove it" (spec §2); its Share is the only way night records leave the phone, and only by the person's own share (D62). Removing the screen removes that path for the pilot's replays.
- **Privacy and Contact rows depend on `AppLinks`**; when the links aren't configured the rows don't show, so a build without them has no way to reach support from the app.
