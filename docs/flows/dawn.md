# Dawn

**What it's for:** Dusk left open on the charger keeps the screen dark through the night, then brightens it over the 30 minutes before the night ends. The person starts it on purpose, every night. Getting past it takes a 3-second hold, and past that the night's lock is still on.

**Implements:** D123 (Dawn), on top of D67 (the pause), D68 (the heads-up, amended: Dawn's reminder is a second notification) and the band's Setup kind (Tonight's band).

**Code:** to be built (#204). Rules in `TollCore` (`Dawn`, `DawnLight`, `DawnRun`), the screen in `TollFeatures/Dawn/`, brightness, battery and heat in one adapter.

## Turning it on, once

```mermaid
flowchart TD
  offerCheck{"Tonight's band, Setup kind: a calm time, a night has ended since setup,<br/>Home, heads-up and gap offers done or put away, an OLED iPhone,<br/>Dawn off and its offer not put away?"}
  offerCheck -->|"yes"| offer["Tonight: Wake to light? Leave Dusk open on the charger. The screen stays dark,<br/>then brightens over the 30 minutes before 7:00 am. Turn on · Not now<br/>render: home-dawn-offer"]
  offerCheck -->|"no"| noOffer(["No card; Settings › Dawn still has it"])
  offer -->|"Not now"| putAway[("state.json: dismissedCards gets dawn")]
  offer -->|"Turn on"| dawnOn[("state.json: dawn on")]
  dawnOn --> answer["In the card's place, once: Dawn is on. Tap Start dawn at night. OK<br/>render: home-dawn-on"]
  answer -->|"OK, or the app goes to the background"| gone(["Gone: held in memory only"])

  settings["Settings › Dawn: the switch, Remind me at bed, See it,<br/>and: Dusk stays open all night, so plug in your phone. The phone stays unlocked while Dawn is on screen.<br/>render: settings-dawn"]
  lcd{"An LCD iPhone?"}
  settings --> lcd
  lcd -->|"yes"| lcdRow["Settings › Dawn: This iPhone's screen can't go fully dark, so Dawn is off.<br/>render: settings-dawn-lcd"]
  lcd -->|"no"| settings2(["The switches work"])
  settings2 -->|"switch on"| dawnOn
  settings2 -->|"switch off"| dawnOff[("state.json: dawn off, reminder off")]
  settings2 -->|"Remind me at bed on"| remindOn[("state.json: dawnReminder on")]
  remindOn --> asked{"iOS asked before?"}
  asked -->|"no"| prompt{{"iOS: notifications prompt (alerts only)"}}
  asked -->|"yes"| plan
  prompt -.->|"Allow or Don't Allow"| plan{"For each of the next 7 nights: Dawn on, reminder on,<br/>the night's block on that night, entitled, iOS allows?"}
  plan -->|"those nights"| pending{{"iOS pending notifications: dawn-epoch at bed<br/>(the lock plus the gap), with the heads-up's plan"}}
  settings2 -->|"See it"| preview["The Dawn screen, 15 seconds: dark, the rise, full light, then back<br/>render: dawn-preview"]

  classDef system stroke-dasharray: 5 3
  class prompt,pending system
```

## Each night

```mermaid
flowchart TD
  reminder{{"Banner at bed: Bed at 11:00 pm. Leave Dusk open on the charger for dawn."}}
  tonight["Tonight in the night's hours, Dawn on: the state as ever, Start dawn under it<br/>render: home-blocked-dawn, home-before-bed-dawn"]
  reminder -->|"tap"| sheet
  tonight -->|"Start dawn"| sheet["Start sheet: Dawn at 6:30 am. Dark until then, full light by 7:00.<br/>Charging, or Not charging · 64%; the phone stays unlocked; Sleep Focus line. Start · Not now<br/>render: dawn-start, dawn-start-unplugged"]
  sheet -->|"Not now"| tonight
  sheet --> power{"Charging, or battery at 40% or more?"}
  power -->|"no"| low["The same sheet: Plug in to start · 32%, Start dimmed until the cable goes in<br/>render: dawn-start-low"]
  low -.->|"the cable goes in"| sheet
  power -->|"yes: Start"| run[("state.json: dawnRun = this night, started")]
  run --> dark["Dawn screen, dark: black, the lowest brightness, the screen kept awake<br/>render: dawn-dark"]
  dark -->|"tap"| shown["The time, Dawn at 6:30 am, Apps locked until 7:00 am, Hold to leave; dim, 10 seconds<br/>render: dawn-tapped"]
  shown -.->|"10 seconds"| dark
  shown -->|"hold 3 seconds, or VoiceOver's Leave dawn and its confirmation"| leave[("dawnRun: stopped, left")]
  leave --> back["Tonight, the person's brightness back, Auto-Lock back<br/>render: home-blocked-dawn"]
  dark -.->|"30 minutes before the night ends"| rise["Dawn: a glow rises from the bottom edge, deep red, amber, warm white;<br/>brightness to full<br/>render: dawn-rise-10, dawn-rise-20"]
  rise -.->|"the night ends"| morning["Full warm light: the time, Done<br/>render: dawn-morning"]
  morning -->|"Done"| doneRec[("dawnRun: ended")]
  morning -.->|"30 minutes"| doneRec
  doneRec --> handBack(["Tonight; Auto-Lock back; iOS restores brightness when the phone locks"])

  dark -.->|"Dusk leaves the front: home gesture, lock button"| closed[("dawnRun: stopped, closed, the time")]
  rise -.->|"the same"| closed
  dark -.->|"unplugged and the battery at 20%"| battery[("dawnRun: stopped, battery")]
  dark -.->|"iOS: thermal state critical"| heat[("dawnRun: stopped, heat")]
  rise -.->|"iOS: thermal state serious"| hold(["The brightness holds where it is"])
  battery --> autoLock(["Auto-Lock back; the phone sleeps as usual"])
  heat --> autoLock
  dark -.->|"a call or the person's alarm"| system{{"iOS's call or alarm over Dusk"}}
  system -.->|"it ends; Dusk is in front again"| dark

  classDef system stroke-dasharray: 5 3
  class reminder,system system
```

## The morning after

```mermaid
flowchart TD
  ended(["The night ended"]) --> rec{"dawnRun for this night?"}
  rec -->|"none, or ended"| plain(["Last night's card as ever"])
  rec -->|"stopped"| line["Last night's card, one line: Dawn stopped at 2:14 am: Dusk was closed<br/>(or: the battery was at 20%; or: the phone was too hot)<br/>render: home-morning-dawn-stopped"]
```

## When Start dawn shows

Dawn on, free nights left or bought, an OLED iPhone, the night's block has hours that include now (from the lock to the night's end), whether or not the person is home, and Dawn not already running. The gap counts: it's inside the lock.

## Doubts
- **Auto-Brightness** may move the brightness Dusk set when the room's light changes; device rows check it.
- **Notifications from other apps** light the screen over Dawn unless a Focus silences them; Dusk can't read the Focus state without a capability it doesn't have, so the sheet only says it.
- **The phone is unlocked while Dawn is on screen.** Anyone at the nightstand can swipe home to the apps the night leaves open. The sheet and Settings say so; an app can't change it.
- **On its side** the black and the light look the same; the tapped time is drawn upright for now. A stand in landscape is a later change.
