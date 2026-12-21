# Before sleep: the buffers and the helpers

**What it's for:** the apps lock a little before sleep and, since #144, stay locked a little after waking. Each buffer grows with the person toward its own target, week by week, unless they fix it. During the buffer before sleep Tonight offers three small helpers for the minutes until sleep, and from bed until wake the same helpers for someone lying awake, led by the advice to get up for a while (D138). This chart covers how the buffers are set (onboarding, the one offer to an install from before D76, Monday's card, Settings › Sleep) and the helpers. People set up before #144 are offered the buffer after by [once-fit-sleep.md](once-fit-sleep.md).

**Implements:** D138 (the helpers after bed for someone lying awake), D135 (the week's changes said before their night: Monday's card with the lock's minutes, tonight's time, the week's nights and why; a held start's own card; the heads-up's "was"; Settings › Sleep's row for the week; Keep fixes; growing stops at 60; personal timing drawn from the turn and only with Health's sleep), D66 and D99 (personal timing: the week's start, moved inside the buffer before sleep, #155), D76, D77 and D83 (the gap, its weekly rule, Monday's card, the offer to older installs), #127 (Monday's judgement runs with Dusk closed), #144 (the buffer after waking, each side's target, the same rule on both sides, a pause counting against the side it was asked in), D80 and D85 (the helpers, their card and capsule, Settings' switch), B-3 (a buffer changed during the night waits until it ends; targets and the helpers' switch apply at once).

**Code:** `TollCore/App/GapRules.swift`, `WeekLock.swift`, `TimingRules.swift`, `Domain/Timing.swift`, `WeekTurn.swift`, `GapSnapshot.swift`, `Domain/Gap.swift`, `TonightCard` (`gapWeek`, `gapOffer`, `beforeBed`), `HomeSnapshot.untilBed`; `TollFeatures/App/AppModel+Gap.swift`, `AppModel+Helpers.swift`, `Settings/BeforeBedRow.swift`, `BeforeBed/HelpersSheet.swift`, `TollData/Audio/BreathTone.swift`.

## The gap

```mermaid
flowchart TD
  newInstall(["Onboarding's Done"]) --> grows15[("state.json: gap and after growing from the starts chosen<br/>(30 and 15 recommended; 0 is none) to the targets chosen (60 and 30 recommended)")]
  olderInstall(["A state file from before the gap"]) --> existing[("state.json: gap 0, fixed, offered")]
  existing --> offerCheck{"Tonight's band free for an offer<br/>(see tonight.md)?"}
  offerCheck -->|"yes"| offerCard["Tonight: Lock apps 30 min before sleep? with the lock and wake times<br/>render: home-gap-offer"]
  offerCard -->|"Turn on"| setGap
  offerCard -->|"Not now: final"| offerGone[("state.json: offered off; the card never returns")]
  offerGone --> notNowNote["In the card's place: gear · You can find it in Settings later.<br/>fades on its own (D137, tonight.md)<br/>render: home-not-now"]

  monday(["The first wake on or after Monday noon: the monitor's daily wake at 12:01 (#127),<br/>or before it the app, another monitor wake or the block screen"]) --> judge{"Each side: grows, and last week's tally for that side says?"}
  judge -->|"smooth week: a step of 15, up to its target, never past 60 (D135)"| changed[("state.json: gap.change or after.change for this week")]
  judge -->|"hard week (2 pauses asked inside that buffer), or Screen Time switched off: a step down"| changed
  judge -->|"anything else, or a fixed gap"| hold(["No change; no card"])
  changed -.->|"the same wake, Dusk open or not"| moved{{"DeviceActivity: the lock's schedule moves to tonight's new start;<br/>from the monitor, the heads-ups go to iOS again at their new times (heads-up.md)"}}
  changed --> weekCard{"Still Monday's night (until Tuesday noon),<br/>nothing blocking, no warning, free nights not over?"}
  weekCard -->|"yes"| gapWeek["Tonight: This week, apps lock 30 min before sleep (the lock's minutes, a held start included);<br/>Mon 14 Dec – Sun 20 Dec · 10:00 pm tonight · Up from 15 after a week with few pauses (an ease: no reason);<br/>with a start held: … · 30 min earlier than your own time, to learn what helps · Your own time is 45 min before sleep, up from 30 …<br/>(when both sides changed, one line names both · Keep last week's)<br/>render: home-gap-week, home-gap-week-timing"]
  gapWeek -->|"Keep 15 every night (only after a rise)"| keepFixed[("state.json: that side fixed at last week's number; the rule won't grow it until Grows over time (D135)")]
  keepFixed --> setGap
  gapWeek -->|"OK"| seen[("state.json: both sides' changes seen; dismissedCards gets timingWeek")]
  changed -.->|"the heads-up, if on (heads-up.md)"| headsUpMoved["Apps lock in 20 min · 9:45 pm – 7:00 am · 45 min before sleep, was 30"]

  settings["Settings: Sleep row<br/>render: settings"]
  settings -->|"tap"| sheet["Settings › Sleep: the hours; each side Grows over time (tonight, grows to at most 60) or Fixed 0–90 / 0–60 min;<br/>the week's row when there's something to say: This week, apps lock … · the week's nights · why · Can grow to 45 min from Mon 21 Dec, if this week has few pauses;<br/>the helpers' switch and the breath's length<br/>render: settings-sleep, settings-sleep-timing-on"]
  sheet -->|"Back"| unchanged(["Nothing changes"])
  sheet -->|"Save"| setGap
  sheet -->|"Save"| helpersNow[("state.json: targets, helpers on or off, breath minutes; at once")]

  setGap{"The night's block on now?"}
  setGap -->|"no"| applyNow[("state.json: gap in force now")]
  setGap -->|"yes"| sameGap{"The same as the one in force?"}
  sameGap -->|"yes"| nothingHeld[("state.json: no pending change; one held before is taken back")]
  sameGap -->|"no"| held[("state.json: gap.pending; applied when the night ends (B-3)")]
  applyNow --> lockMoves["Tonight: Apps lock at … · N min before sleep;<br/>the strip's lower steps either side of the moon; heads-up moves<br/>render: home-evening"]
  held -.->|"the night ends: the monitor or the app reconciles"| applyNow

  classDef system stroke-dasharray: 5 3
  class moved system
```

The monitor's turn is a daily DeviceActivity interval from 12:01 to 12:16, `t.1201-1216`, set by every saved reconcile once set up, while free nights are left or Dusk is bought (`WeekTurn`; every day since D130, as the last wake after a missed morning). Its start and its end both reconcile, so a start before the first unlock after a restart still gets a second chance. On days other than Monday it changes nothing, unless a missed morning left a shield up.

## Personal timing's start

For a person who chose personal timing and Apple Health (D65), the sleep model moves the lock's start 30 minutes either way, or not at all, and holds it for a week, Monday to Sunday by the night's date (D66, D99). Bed and wake never move. It's chosen from the one-time offer after the first week ([once-personal-timing.md](once-personal-timing.md)) or Settings › Sleep's switch ([settings.md](settings.md)), both needing Health's sleep on 5 of the last 14 nights (D135); turning it on draws this week's start at once, once the week has turned. A week's start is drawn from Monday noon, after the buffers are judged, so Monday's card says the week's lock once (D135). While a held start isn't the person's own, Tonight's line under the time gives the reason in place of "N min before sleep" (`render: home-timing-held`).

```mermaid
flowchart TD
  open(["Dusk opens: the nights are recorded, Health corrects them, model.json moves on"]) --> askCheck{"Personal timing and Health on, Health's sleep on 5 of the last 14 nights,<br/>the night's week turned (Monday noon, D135), the night's lock not on<br/>and 90 min or more away, and no start held for that night's week?"}
  askCheck -->|"no"| asIs(["The lock stays as it is"])
  askCheck -->|"yes"| allowed["The starts the buffer before sleep allows:<br/>never after bed, never past 90, never earlier past 60 (D101)"]
  allowed --> draw{"SleepModel.chooseStart: the latest hold, from state.json or the night log,<br/>still in this week and allowed?"}
  draw -->|"yes: kept, nothing drawn"| inForce
  draw -->|"no: drawn with the kept generator"| inForce[("state.json: timing.history gets the start from that night;<br/>timing.generator")]
  inForce --> lockMoves2["Tonight: Apps lock at …, the start included, and the reason in the minutes' line;<br/>the strip, the heads-ups to the week's end (the first says … before sleep, was …)<br/>render: home-timing-held"]
  inForce --> weekStart{"Away from the person's own, and its card not answered since this start was drawn?"}
  weekStart -->|"yes, until noon after its first night, nothing locked"| timingCard["Tonight: timing glyph · This week, apps lock 60 min before sleep;<br/>Wed 16 Dec – Sun 20 Dec · 9:30 pm tonight · 30 min earlier than your own time, to learn what helps; OK<br/>(Monday's card says it instead when a buffer changed too)<br/>render: home-timing-week"]
  timingCard -->|"OK"| timingSeen[("state.json: dismissedCards gets timingWeek; a new start away from their own clears it")]
  inForce -.->|"the same reconcile"| moved2{{"DeviceActivity: the lock's schedule moves"}}

  reconcile(["Any wake between nights: the app, the monitor's sweep or noon wake, the block screen"]) --> keep{"The next night still in the start's week, the buffer still allowing it,<br/>personal timing still on?"}
  keep -->|"yes"| asIs
  keep -->|"no"| plan[("state.json: no start from the next night: the plan")]
  plan -.-> moved2
  plan -.->|"the app's next opening"| askCheck

  night(["A night ends"]) --> record[("nights.jsonl: policy held, hold_start, settled,<br/>the start's offset and chance, on every night of the week")]

  classDef system stroke-dasharray: 5 3
  class moved2 system
```

A change to the buffer before sleep that the start no longer fits gives that night back to the plan, and the app draws again for the rest of the week on its next opening. Nights the app isn't opened before run at the plan and are recorded "fixed". The noon wake (`WeekTurn`) also runs while a start is held, as a second chance after Sunday night's end.

## The helpers in the gap

```mermaid
flowchart TD
  lock(["The lock starts: bed minus the gap"]) --> inGap{"The night locked, not paused, before bed,<br/>helpers on?"}
  inGap -->|"no"| plain["Tonight: Apps locked until …<br/>render: home-blocked"]
  inGap -->|"yes"| capsule["Tonight: a grey Before sleep capsule under the pauses<br/>render: home-before-bed"]
  capsule --> cardCheck{"No warning, and the card not answered before?"}
  cardCheck -->|"yes"| card["Tonight: Something for the next N minutes?<br/>render: home-before-bed-card"]
  card -->|"Not now: final"| answered[("state.json: dismissedCards gets beforeBed")]
  answered --> beforeBedNote["In the card's place: gear · You can find it in Settings later.<br/>fades on its own (D137); the capsule stays<br/>render: none"]
  card -->|"Show me"| answeredOpen[("state.json: dismissedCards gets beforeBed")]
  answeredOpen --> choices
  capsule -->|"Before sleep"| choices
  choices["Pick one. Each ends with the phone down.<br/>render: before-bed"]
  choices -->|"Not now"| closed(["Sheet closes"])
  choices -->|"Write tomorrow's list"| listPage["The list, on paper<br/>render: before-bed-list"]
  choices -->|"Breathe for 3 minutes"| breathePage["Breathe: the tone plays, Stop<br/>render: before-bed-breathe"]
  choices -->|"Try this in bed"| wordsPage["The word game<br/>render: before-bed-words"]
  listPage --> logged[("transitions.jsonl: helperList, helperBreathe or helperWords;<br/>the night record's private helper field")]
  breathePage --> logged
  wordsPage --> logged
  breathePage -.->|"the tone: AVAudioEngine, keeps playing when locked, fades at the end;<br/>a call, an alarm or headphones out stop it"| tone{{"iOS audio session"}}
  breathePage -->|"Without sound (D140)"| feltPage["Breathe, without sound: keep Dusk open and rest the phone face down on you;<br/>a slow swell each in-breath, The vibration ends at …, Stop, Use the tone<br/>render: before-bed-breathe-silent"]
  feltPage -->|"Use the tone"| breathePage
  feltPage --> kept[("state.json: helpers.silent, so the next breath starts the same way")]
  feltPage -.->|"Core Haptics while Dusk is in front; the screen kept awake;<br/>leaving Dusk ends it"| haptics{{"iOS haptic engine"}}
  feltPage -->|"Stop, then Done or Something else"| closed
  listPage -->|"Something else"| choices
  breathePage -->|"Something else"| choices
  wordsPage -->|"Something else"| choices
  listPage -->|"Done"| closed
  breathePage -->|"Done"| closed
  wordsPage -->|"Done"| closed
  plain -.->|"bed comes: the capsule asks Lying awake? instead"| inBed
  inBed{"Bed to wake (D138): the night locked, not paused, helpers on?"}
  inBed -->|"no"| noCapsule(["No capsule; from wake on, the night is over"])
  inBed -->|"yes"| awakeCapsule["Tonight: the same grey capsule in the same place, moon.haze · Lying awake?<br/>render: home-blocked, home-blocked-dawn"]
  awakeCapsule -->|"Lying awake?"| awakeChoices["Lying awake? · If it's been a while, get up and do something quiet in dim light.<br/>Go back to bed when you feel sleepy. · Or pick one here. Each ends with the phone down.<br/>The same three, the same pages (Sleep help's advice, D134)<br/>render: home-awake"]
  awakeChoices -->|"a helper"| awakeLogged[("transitions.jsonl: the helper's line, as before bed;<br/>the record's helper field keeps only one opened before bed")]
  awakeChoices -->|"Not now"| closed
  awakeLogged -.->|"a log line only: the shield, the pauses and the night stay as they are"| inBed

  classDef system stroke-dasharray: 5 3
  class tone,haptics system
```

Breathing without sound (D140) is the same breath and minutes as the tone, felt as a slow swell through each in-breath and nothing through each out-breath. iOS plays haptics only while the app is in front, so it asks for Dusk open and keeps the screen awake while it runs. A phone without haptics has no "Without sound" link and keeps the tone.

## Doubts
- **Helpers after bed** (D138): the entry is Tonight's quiet capsule, in the before-bed capsule's place, rather than the pause sheet a blocked app leads to, which is about the pause. Someone has to open Dusk to find it. Opening one writes the helper's log line, as before bed; the night record's private `helper` takes only one opened before bed, so its meaning for the sleep model doesn't change.
- **Keep fixes** (D135): "Keep 15 every night" puts last week's number back as a fixed buffer, so the next week with few pauses doesn't grow it back. Growing comes back only from Settings › Sleep.
- **Notice without opening Dusk** is the heads-up's "was" clause only; with the heads-up off, a change is said in the app, from the turn (D135).
- **Monday's card can be missed.** It shows only between Monday noon and Tuesday noon, and only while nothing blocks, so a person who opens Dusk only inside a long Study block that day never sees it; the change still applies. That matches D76's "this week's gap" but isn't stated anywhere.
- **The offer to older installs** has no "seen" flag beyond `offered`; "Turn on" and "Not now" both clear it (`GapRules.set` clears it too), so changing the gap in Settings also removes the offer. Matches the code; D83 doesn't say.
- **Settings' Save sends each buffer even when unchanged** (`saveSleep` always sends `.buffer`). Fixed (#141): during the night, a buffer equal to the one in force holds nothing (`GapRules.set`), so Settings never says a change is waiting when nothing changed; choosing the one in force again takes back a held change.
- **A pause in the gap** shows "Paused until"; the capsule hides while paused (`untilBed` needs the blocked hero) and returns if the pause ends before bed.
