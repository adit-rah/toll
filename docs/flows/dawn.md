# Dawn

**What it's for:** Dusk left open on the charger keeps the screen dark through the night, then brightens it over the 30 minutes before the night ends. The person starts it on purpose, every night. Getting past it takes a 3-second hold, and past that the night's lock is still on.

**Implements:** D123 (Dawn), D132 (tonight's reminder survives a plan made in the gap; it never turns the heads-up on), D134 (it makes no sound, the screen faces the person, Sleep Focus only if used; the brightness handed back dim in the dark part, and as Dusk leaves the front), on top of D67 (the pause), D68 (the heads-up, amended: Dawn's reminder is a second notification) and the band's Setup kind (Tonight's band).

**Code:** `TollCore/Domain/Dawn.swift` (`Dawn`, `DawnRun`, `DawnChange`, `DawnPower`, `DawnHeat`), `Domain/DawnLight.swift` (the light at any instant, See it's, and `handBack`: the brightness handed back, D134), `Domain/DawnUpright.swift` (the words' turn for how the phone stands), `App/DawnRules.swift` (`DawnNight`: when Start dawn shows, when Start is allowed, the stop rules, the record, last night's line), `App/DawnSheet.swift` (the start sheet's words), `App/DawnReminder.swift` (the reminder's plan), `App/HomeSnapshot+Dawn.swift` (`DawnContext`), `TonightCard.dawn`, `TonightBand.Item.dawnOn`, `Copy+Dawn.swift`, `TollConfig.dawn`; `TollData/Dawn/DawnDevice.swift` (the one adapter: brightness, Auto-Lock, battery, heat, the phone's model), `TollData/Notifications/NotificationTaps.swift` (the reminder's tap); `TollFeatures/Dawn/` (`DawnPresenter`: sheet then screen; `DawnStartSheet`; `DawnSession`: the screen's clock, checks and record; `DawnView`, `DawnInfo`, `DawnGlow`; `DawnSettings`: the row and Settings › Dawn; `DawnPreview`: See it), `App/AppModel+Dawn.swift`; `TollUI/Tokens/DawnColors.swift`.

Dawn keeps its own colours (`DawnColor`) whatever the palette; its words after a tap are `#C08770` since D166. The screens under it, and its start sheet, are drawn in the Night palette until the lock ends (D166, `render: dawn-start`, `dawn-tapped`).

## Turning it on, once

```mermaid
flowchart TD
  offerCheck{"Tonight's band, Setup kind: a calm time, a night has ended since setup,<br/>Home, heads-up and gap offers done or put away, an OLED iPhone,<br/>Dawn off and its offer not put away?"}
  offerCheck -->|"yes"| offer["Tonight: Wake to light? Leave Dusk open on the charger. The screen stays dark,<br/>then brightens over the 30 minutes before 7:00 am. It makes no sound, so keep your alarm set.<br/>Turn on · Not now<br/>render: home-dawn-offer"]
  offerCheck -->|"no"| noOffer(["No card; Settings › Dawn still has it"])
  offer -->|"Not now: final"| putAway[("state.json: dismissedCards gets dawn")]
  putAway --> notNowNote["In the card's place: gear · You can find it in Settings later.<br/>fades on its own (D137, tonight.md)<br/>render: home-not-now"]
  offer -->|"Turn on"| dawnOn[("state.json: dawn.on")]
  dawnOn --> answer["In the card's place, once, the sunrise tile amber with a tick: Dawn is on. Each night, tap Start dawn.; no button<br/>render: home-dawn-on"]
  answer -->|"after band.fadeSeconds (6 s) it fades; with VoiceOver, once Tonight is left; or the app goes to the background (D137)"| gone(["Gone: held in memory only"])

  settingsRow["Settings: Dawn · On, Off, or Not on this iPhone<br/>render: settings"]
  settingsRow -->|"tap"| lcd{"An LCD iPhone?"}
  lcd -->|"yes"| lcdRow["Settings › Dawn: what it does, and: This iPhone's screen can't go fully dark, so Dawn is off.<br/>render: settings-dawn-lcd"]
  lcd -->|"no"| settings["Settings › Dawn: what it does; the switch; Remind me at bed (while on), with the time;<br/>See it; and: Dusk stays open all night, so plug in your phone and leave it facing you. It won't lock by itself<br/>while Dawn is on screen. Dawn makes no sound, so keep your own alarm set.<br/>No tab bar, as in Settings › Sleep (#207)<br/>render: settings-dawn"]
  settings -->|"switch on"| dawnOn
  settings -->|"switch off"| dawnOff[("state.json: dawn off, reminder off")]
  settings -->|"Remind me at bed on"| remindOn[("state.json: dawn.reminder")]
  remindOn --> asked{"iOS asked before?"}
  asked -->|"no"| prompt{{"iOS: notifications prompt (alerts only)"}}
  asked -->|"yes"| plan
  prompt -.->|"Allow or Don't Allow"| plan{"Dawn on, reminder on, an OLED iPhone, iOS allows?<br/>In the gap before bed, tonight's bed on tonight's hours;<br/>then each night to 7: the night's block on that night, free or bought"}
  plan -->|"those nights"| pending{{"iOS pending notifications: dawn-epoch at bed<br/>(the lock plus the gap), replaced with the heads-up's plan"}}
  settings -.->|"iOS said no to notifications"| remindDenied["Remind me at bed · Notifications are off for Dusk in iOS Settings, leaves for iOS Settings<br/>render: none"]
  settings -->|"See it"| preview["Pushed, full screen: the light in 15 seconds, brightness and all:<br/>dark, the rise, full light, then back; a tap goes back sooner<br/>render: dawn-preview"]

  classDef system stroke-dasharray: 5 3
  class prompt,pending system
```

## Each night

```mermaid
flowchart TD
  reminder{{"Banner at bed: Bed at 10:30 pm. Start dawn and leave Dusk open on the charger."}}
  tonight["Tonight in the night's hours, Dawn on: the state as ever, Start dawn under it, a quiet capsule<br/>render: home-blocked-dawn, home-before-bed-dawn"]
  reminder -->|"tap: if Start dawn would show now"| sheet
  tonight -->|"Start dawn"| sheet["Start sheet: Dawn at 6:30 am. Dark until then, full light by 7:00 am.<br/>Charging, or Not charging · 64%; Leave the phone facing you. It won't lock by itself while Dawn is on screen;<br/>Dawn makes no sound. Keep your own alarm set; If you use Sleep Focus, other apps' notifications stay off the screen.<br/>Start · Not now<br/>(started in the rise: Dawn started at 6:30 am. Full light by 7:00 am.)<br/>render: dawn-start, dawn-start-unplugged"]
  sheet -->|"Not now, or swiped away"| tonight
  sheet --> power{"Charging, or battery at 40% or more?"}
  power -->|"no"| low["The same sheet: Plug in to start · 32%, Start dimmed until the cable goes in (read every 2 s)<br/>render: dawn-start-low"]
  low -.->|"the cable goes in"| sheet
  power -->|"yes: Start"| run[("state.json: dawn.run = this night, started")]
  run --> dark["Dawn screen, once the sheet has gone: black, the lowest brightness, Auto-Lock off,<br/>status bar and home indicator hidden; checks the clock, battery and heat once a minute<br/>render: dawn-dark"]
  dark -->|"tap"| shown["The time, Dawn at 6:30 am, Apps locked until 7:15 am, Hold to leave; dim, 10 seconds<br/>(during the rise: Full light by 7:00 am, on a patch of black);<br/>upright for how the phone stands, read only while words show<br/>render: dawn-tapped, dawn-tapped-side, dawn-rise-20-tapped"]
  shown -.->|"10 seconds; with VoiceOver on, not until it's off (D139)"| dark
  shown -->|"hold 3 seconds: Leaving in 3, 2, 1; or VoiceOver's Leave dawn and Leave dawn?"| leave[("dawn.run: stopped, left")]
  leave --> leaveWhen{"Before the rise?"}
  leaveWhen -->|"yes: the dark part"| backDim["Tonight dim: 10%, or the person's own if dimmer (D134); Auto-Lock back;<br/>iOS puts the person's own back at the next lock<br/>render: home-blocked-dawn"]
  leaveWhen -->|"no: the rise"| back["Tonight, the person's brightness back, Auto-Lock back<br/>render: home-blocked-dawn"]
  dark -.->|"30 minutes before the night ends (wake)"| rise["Dawn: a glow rises from the bottom edge, deep red, amber, warm white;<br/>brightness to full; redrawn every 2 seconds<br/>render: dawn-rise-10, dawn-rise-20"]
  rise -.->|"the night ends at wake"| morning["Full warm light: the time, Done, upright for how the phone stands<br/>render: dawn-morning, dawn-morning-side"]
  morning -->|"Done"| doneRec[("dawn.run: ended")]
  morning -.->|"30 minutes"| doneRec
  doneRec --> handBack(["Tonight; the person's brightness back; Auto-Lock back"])

  dark -.->|"Dusk leaves the front: home gesture, lock button, app switcher"| inactive["Scene inactive, still in the foreground: the brightness handed back (D134),<br/>dim in the dark part, the person's own in the rise and the morning; Auto-Lock still off"]
  rise -.->|"the same"| inactive
  morning -.->|"the same"| inactive
  inactive -.->|"back without leaving: Control Center, the switcher, a call"| again(["Dusk active: Dawn's brightness set again, the run goes on"])
  inactive -.->|"background"| closed[("dawn.run: stopped, closed, the time")]
  closed --> closedBack(["Auto-Lock back; Tonight next time Dusk opens. If iOS ignored the handed-back brightness,<br/>it restores the person's when the phone locks (device rows 357 to 359)"])
  dark -.->|"unplugged and the battery at 20%"| battery[("dawn.run: stopped, battery")]
  dark -.->|"iOS: thermal state critical"| heat[("dawn.run: stopped, heat")]
  rise -.->|"iOS: thermal state serious"| hold(["The brightness holds where it is until it cools"])
  battery --> autoLock(["Black at the lowest brightness, Auto-Lock back: the phone sleeps as usual;<br/>a tap says Dawn stopped: the battery is at 20% (or: the phone is too hot)"])
  heat --> autoLock
  dark -.->|"a call or the person's alarm"| system{{"iOS's call or alarm over Dusk"}}
  system -.->|"it ends; Dusk is in front again: the brightness set again"| dark
  open(["Dusk opens with a run left open and no Dawn screen<br/>(ended without going to the background)"]) -.-> closed

  classDef system stroke-dasharray: 5 3
  class reminder,system system
```

## The morning after

```mermaid
flowchart TD
  ended(["The night ended"]) --> rec{"dawn.run for this night?"}
  rec -->|"none, ended or left"| plain(["Last night's card as ever"])
  rec -->|"stopped: closed, battery or heat"| line["Last night's card, open, under the night's lines, with the sunrise: Dawn stopped at 2:14 am: Dusk was closed<br/>(or: the battery was at 20%; or: the phone was too hot)<br/>render: home-morning-dawn-stopped"]
```

## When Start dawn shows

Dawn on, free nights left or bought, an OLED iPhone, the night's block on, now inside its lock hours (from the lock) and before the night ends at wake, whether or not the person is home, and the Dawn screen not already up (`DawnRules.offer`). The gap counts: it's inside the lock. The buffer after waking doesn't: the night has ended, and the rise with it.

**The reminder in the gap (D132).** Any plan handed to iOS replaces everything pending, and one is made in the gap before bed whenever Dusk opens or sends a command, which is when people use the helpers. The night is already on then, so the plan used to start after tonight's end and dropped tonight's reminder; it now keeps tonight's bed while it's still ahead, on tonight's hours (a held edit waits for the night's end), and the nights after follow. iOS allowing notifications for the reminder doesn't turn on the heads-up: it waits for its own Turn on ([heads-up.md](heads-up.md)).

## Doubts
- **Auto-Brightness** may move the brightness Dusk set when the room's light changes; device rows check it.
- **Notifications from other apps** light the screen over Dawn unless a Focus silences them; Dusk can't read the Focus state without a capability it doesn't have, so the sheet only says it.
- **The phone doesn't lock while Dawn is on screen.** Anyone at the nightstand can swipe home to the apps the night leaves open. The sheet and Settings say so; an app can't change it.
- **Brightness set as the scene goes inactive** (D134) is allowed by Apple's documentation but not promised to land before the home screen shows; device rows 357 to 359 find out. Control Center and the app switcher make the scene inactive too, so the brightness steps to the handed-back level and back while they're up.
- **A call that sends Dusk to the background** ends Dawn as "closed", like the home gesture; whether a call or an alarm does, rather than only covering Dusk, is device row 309's to find.
- **On its side** the black and the light look the same, and the glow still rises from the phone's bottom edge. Only the words turn: the tap's and the morning's are drawn upright for how the phone stands (#207). Whether the glow should rise from the stand's bottom edge instead is open.
