# Your sleep, the sky and landmarks

**What it's for:** the second tab. It opens onto the person's sky, where each night the lock ran is one star, in a fixed order that completes real constellations. Under it, when the sleep model has found one, what starting the lock 30 minutes earlier did (#189); then how the person's nights are changing (#88): when they fell asleep, how long, how steady, and how often they reached for a locked app, each against their own first nights, from Health's sleep or, without it, Dusk's own nights. Then Apple's own count of screen time after bed last night (#65), then this week as seven dots, a personal best when there is one, and the hours locked over 7 days, 30 days or all time. At 7, 30, 100 and 365 nights a landmark morning offers the sky as a picture to share; nothing leaves the phone otherwise.

**Implements:** D171 (Locked on time), D157 (VoiceOver says the nights, the figures complete and the one being drawn), D147 (the switch to keep that copy), D143 (the nights come back from the Keychain after a reinstall or on a new phone, with Health's sleep read back), D138 (the insight in weeks compared, its range in the sentence, Apple Health named; nothing clear said past 28 nights; nights that didn't lock and nights with no sleep in Health marked apart on the week), D135 (Health's measures name Apple Health), D63 (the tab), D65 (true numbers, no shortfall), D69 (the week, "A new week", personal bests), D79 and D81 (the sky, landmarks, sharing only at landmarks), D82 (the free nights frozen after the trial), D84 (every range reads the night records), D88 (the full-bleed sky, its light by the phone's hour, a star's night in a popover, the newest star's arrival), #87 and #88 (the measures and their trends), #165 (the change lines judged weekly, robust, spent over the looks), #65 (Apple's screen time after bed, its own row), #189 (the sleep model's insight), D155 (the tab's star glyph; the newest star shown first on Tonight's row on the first morning and landmark mornings).

**Code:** `TollCore/App/YourSleep.swift`, `SleepTrends.swift` (the measures, `TollConfig.trends`), `LockRule.swift` and `LockRecord.swift` (Locked on time), `TrendWeeks.swift` (the weekly judgement; its reference is `datascience/trends/`), `PastNight.swift` (`merged`, `NightsRan`), `InsightsSnapshot.swift`, `ModelReading.swift` (the insight, as `TollData`'s `ModelStore.reading` hands it over), `NightMarks.swift` (the dots and their marks), `Sky.swift`, `SkyCatalogue.swift`, `SkyStars.swift`, `SkyLayout.swift`, `SkyArt.swift`; `TollFeatures/Insights/` (`InsightsView`, `FindingCard`, `TrendCards`, `TrendChart`, `SkyHeader`, `SkyScene`, `SkyStarsLayer`, `SkyBackdrop`, `SkyPoster`, `SleepCards`); `Home/LandmarkLine.swift`; `AfterBed/AfterBedRow.swift` and `TollCore/App/AfterBed.swift` (last night for Apple's report), `ios/Report/` (the report extension); `AppModel.recordNights`.

> **Being reworked:** the sky's names are being changed on another branch at the time of writing. The chart is `main`'s; the flow should not change, only the words.

```mermaid
flowchart TD
  foreground(["Each foreground"]) --> record[("nights.jsonl: one line per ended night not yet recorded<br/>(built from transitions.jsonl)")]
  record --> keepSwitch{"Keep a copy of your nights? (D147, Keychain nights.keep)"}
  keepSwitch -->|"off: every year's items erased, nothing brought back"| merge
  keepSwitch -->|"on (the default)"| ledger[("Keychain and iCloud Keychain: the night ledger (D143)<br/>nights the log lacks from before this phone's first own night (or tonight) are appended to it (a reinstall, a new phone, a backup restore);<br/>then every night in the log is added to the ledger, never Health's sleep")]
  ledger --> readBack{"Health chosen, and nights came back that Health's sleep wasn't read back for?<br/>(App Group: ledger-readback.txt)"}
  readBack -->|"yes"| healthBack[("Each restored night gets Health's sleep as a correction,<br/>read back to the earliest of them")]
  readBack -->|"no"| merge
  healthBack --> merge
  record --> merge["Nights: the records, plus the log's nights not recorded yet; a record wins"]
  tab(["The Your sleep tab (star glyph, D155), or last night's star on Tonight's row, which opens it at the sky<br/>render: insights"]) --> merge
  merge --> anyRan{"Any night the lock ran?"}
  anyRan -->|"no"| emptySky["Your sky, empty: dust, the Milky Way, the moon, the land;<br/>Your first star comes with your first locked night.<br/>Before any night has ended (YourSleep.beforeFirstNight), only Add your sleep from Apple Health (if Health wasn't chosen)<br/>and the night as planned follow: no measures, week or ranges, each of which would be empty (D161)<br/>render: sleep-sky-0"]
  anyRan -->|"yes"| sky["Your sky: one star per night locked, completed figures named;<br/>N nights locked on the land;<br/>VoiceOver: Your sky. 23 nights locked. The Big Dipper, Cassiopeia and the Little Dipper complete; Orion has 4 stars so far. Past 4 figures, counted: 14 constellations complete. (D157)<br/>render: sleep-sky-5, sleep-sky-30, sleep-sky-100"]
  sky --> light{"The phone's hour when the tab opens?"}
  light -->|"from 4 pm"| evening(["Evening light<br/>render: sleep-sky-evening"])
  light -->|"from 9 pm"| night(["Night light<br/>render: sleep-sky-night"])
  light -->|"from 5 am"| morningLight(["Morning light<br/>render: sleep-sky-morning"])
  sky --> newest{"More nights than this phone last showed?<br/>(UserDefaults dusk.sky.seen; Tonight's row counts too, D155)"}
  newest -->|"yes"| arrives["The newest star brightens, then its lines draw, once;<br/>a 200 ms crossfade with Reduce Motion"]
  arrives --> seen[("UserDefaults: dusk.sky.seen = nights")]
  newest -->|"no"| still(["Drawn as it was"])
  sky -->|"tap within 22 pt of a lit star"| starNight["A popover (a sheet at accessibility sizes): the night's date,<br/>Locked 10:15 pm – 7:00 am<br/>render: sleep-sky-star"]
  sky -.->|"past 150 nights: the stars light again, brighter"| secondPass["render: sleep-sky-180"]
  sky --> landmarkCheck{"The newest night was a landmark (7, 30, 100, 365),<br/>and the next night hasn't started?"}
  landmarkCheck -->|"yes"| shareButton["Share beside the count;<br/>VoiceOver adds: Last night's star completed Orion. (D157)<br/>render: sleep-sky-30"]
  shareButton -->|"Share"| shareSheet{{"iOS share sheet: the 1080 × 1920 poster, made on the phone<br/>render: sky-share"}}

  tab --> found{"The sleep model shows its insight?<br/>(ModelStore.reading at launch and after each refresh; never before 28 usable nights, D113)"}
  found -->|"yes, sooner"| soonerCard["Under the sky, before the measures: What Dusk found;<br/>timing glyph · arrow.up.right · Asleep sooner (the way, no number) ·<br/>In weeks when apps locked 30 min earlier, you fell asleep 5 to 19 min sooner. ·<br/>heart.text.square · From 34 nights of sleep in Apple Health (D138)<br/>render: sleep-insight-sooner"]
  found -->|"yes, later"| laterCard["The same card: arrow.down.right · Asleep later ·<br/>In weeks when apps locked 30 min earlier, you fell asleep 3 to 14 min later. ·<br/>From 41 nights of sleep in Apple Health<br/>render: sleep-insight-later"]
  found -->|"no, personal timing on"| learnedEnough{"28 usable nights or more?"}
  learnedEnough -->|"no"| learning["Under the measures, a footnote with the timing glyph: Dusk is still learning what helps your sleep,<br/>from 18 nights of sleep in Apple Health so far. Anything it finds shows here.<br/>render: sleep-learning"]
  learnedEnough -->|"yes"| nothingClear["The same footnote: Nothing clear yet from 34 nights of sleep in Apple Health.<br/>Dusk keeps comparing, and anything it finds shows here. (D138)<br/>render: none"]
  found -->|"no, timing off"| noFinding(["Nothing about it"])
  soonerCard -.->|"the insight stops holding (PersonState.shown falls away)"| learning
  merge --> source{"Health's sleep on 3 or more of the last 7 nights?"}
  source -->|"yes"| healthMeasures["Night by night: Asleep by, Time asleep, How steady, Reaching for your phone;<br/>From Apple Health, on this phone (D135)<br/>render: sleep-health-improving, sleep-health-flat, sleep-health-noisy"]
  source -->|"no, Health chosen"| healthEmpty["Dusk's stand-ins: Phone down by, How steady, Reaching for your phone;<br/>No sleep found in Apple Health; a watch adds it if Dusk has access. (D133, D161)<br/>render: sleep-health-empty"]
  source -->|"no, Health not chosen"| duskMeasures["The same stand-ins; From Dusk's own nights, not measured sleep. (D161);<br/>Add your sleep from Apple Health<br/>render: sleep-dusk"]
  duskMeasures -->|"Add your sleep from Apple Health"| healthSheet{{"iOS: Health's read access, sleep only"}}
  healthSheet -.->|"whatever iOS answers"| healthChosen[("state.json: health = true; recent records corrected")]
  healthMeasures --> enough{"For each measure: 3 or more values in the last 7 nights<br/>(How steady: 7 in the last 14)?"}
  healthEmpty --> enough
  duskMeasures --> enough
  enough -->|"no measure has"| noMeasures["How your nights change shows here after a few nights."]
  enough -->|"yes"| measureCard["Its value (a trimmed mean, moving each night), the last 14 nights as dots or bars"]
  measureCard --> compare{"The week judged at the latest Monday noon: 7 first nights (14 for How steady)<br/>and 5 of that week's nights after them (10 of its two weeks)?"}
  compare -->|"no"| noCompare(["No comparison: render: sleep-few"])
  compare -->|"yes"| clears{"The change clears the floor and this look's test<br/>(spent over the weekly looks; a change said last week keeps the first look's)?"}
  clears -->|"yes, the way it improves"| toward["arrow.up.right: 25 min earlier than your first 7 nights"]
  clears -->|"yes, the other way"| awayWay["arrow.down.right: 20 min later than your first 7 nights"]
  clears -->|"no"| same["equal: About the same as your first 7 nights"]
  toward -.->|"held until the next Monday noon"| measureCard
  measureCard -.-> afterBed["Under the measures, with Screen Time on and a night ended: Screen time after bed,<br/>Last night, from Screen Time, and Apple's number, drawn by the report extension; Dusk never reads it<br/>render: insights (a placeholder bar where the number goes)"]
  noMeasures -.-> afterBed
  merge --> week{"Where in the week?"}
  week -->|"Monday night to Sunday night"| thisWeek["This week: seven dots. Filled: the lock ran; with heart.slash cut out of it, it ran and<br/>Apple Health has no sleep for it (Health chosen, and Health has sleep on another of the seven).<br/>Hollow with lock.slash: due and didn't lock; with its glyph: away, after the trial, Screen Time off.<br/>Under them, only for the marks shown: lock.slash Apps didn't lock. ·<br/>heart.slash No sleep in Apple Health. It may not have been recorded. (D138)<br/>render: insights, sleep-nights-marked"]
  week -->|"Sunday's night ended, Monday's not started"| newWeek["A new week: N nights last week over seven empty dots<br/>render: sleep-monday"]
  week -->|"the free nights over, not bought"| freeNights["Your free nights: one row of seven<br/>render: sleep-after-trial"]
  thisWeek --> best{"This week beats every earlier week?"}
  best -->|"yes"| bestCard["N nights this week · Your most in a week<br/>render: sleep-best"]
  merge --> anyDue{"In the last 30 nights, one apps were due to lock? (LockRule, D171)"}
  anyDue -->|"yes"| lockRecord["Under the week: Locked on time, 26 of 28;<br/>then any that didn't lock, locked late, or Dusk can't tell<br/>render: sleep-record, sleep-health-improving"]
  anyDue -->|"no"| noRecord(["No card"])
  merge --> ranges["Over time: 7 days, 30 days, All time; hours locked;<br/>when you closed a locked app, by hour, if any taps<br/>render: insights"]
  ranges -->|"segmented control"| ranges

  tonightMorning["Last night's card on Tonight on a landmark: the completed shape under last night's moon,<br/>30 nights. Orion is in your sky., Share<br/>render: home-morning-landmark"]
  tonightMorning -->|"Share"| shareSheet

  classDef system stroke-dasharray: 5 3
  class shareSheet,healthSheet system
```

## What the sky is made of
Nothing about the sky is stored. It is worked out each time from the nights the lock ran (`NightsRan`: the night records, the transition log and the state together) and the fixed order in `SkyCatalogue`. The only thing kept is how many nights this phone last showed (`dusk.sky.seen`), so the newest star arrives once. On the first morning and landmark mornings Tonight's last-night row shows the star first and counts it, so it arrives there and is simply there on Your sleep (D155). See `data.md`.

## Doubts
- **The measures are only as true as their nights.** Without Health, "Phone down by" is the last reach for a locked app, which says nothing on a night with no reach and hasn't been checked against measured sleep; it is named as Dusk's own and never as sleep. The first nights are the first seven with a value since setup, not Health's history before Dusk.
- **The sleep model's insight says "in weeks when", never "because"** (D138; a test checks no sentence says it). The start was randomized, but a week at a time, so at the 28-night minimum the finding rests on four or five weeks, any of which can hold an exam or a trip. The range sits in the sentence; the headline gives only the way. It is read from `model.json` once at launch and after each refresh, and held in memory, so it changes only between openings. An insight that stops holding leaves without a word; the learning footnote takes its place while timing is on. A person settled back at their own time (the range inside ±15 min, D66) has no insight and keeps reading "still learning".
- **Nights reach the records only on foreground.** Until Dusk is opened, the log's nights fill in; if Dusk isn't opened for long enough that the log is trimmed past a night before it's recorded, that night's star never comes. See `data.md`, risk 3.
- **Changing the catalogue's order, or the rule for a night that ran, redraws every person's sky** and moves which star belongs to which night (`YourSleep.starNight` is positional). Nothing records the order a person's stars were lit in.
- **A landmark's Share on Tonight and on Your sleep both last until the next night starts:** Your sleep while the newest star is new (`Sky.isNew`), Tonight in last night's card, which floats until noon and then opens from the strip's start.
- **The free nights' frozen dots:** `sleep-after-trial` (#129).
- **No sleep in Apple Health** can be a night not recorded (a watch off or charging, a late sync) as much as a night without sleep, so the key says so. Health's sleep arrives as a correction on a later opening, and the mark goes then. With Health chosen and no sleep on any of the seven nights, nothing is marked: the measures already say Health has none (D138).
