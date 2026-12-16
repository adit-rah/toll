# Tonight through a day

**What it's for:** Tonight is the glance: what the night is doing now, what to do about it if anything, and the whole day as a strip. This chart covers what the state shows and in which order the code decides it, Tonight's band (which card, and last night's row, when), what each part opens, and how a day moves through the states.

**Implements:** D63 and D64 (Tonight is a tab and a composition), D69 (last night's card, a review since the founder's call of 25 Nov), D73 (one quiet line for another block), D75 (eyebrows say what the time means; the strip is the whole day; only what's tappable looks tappable), D76 and D83 (the lock before bed), D80 and D85 (Before bed), D86 (the card floats and never moves the state), the band system (one rule for the band, amending D86, D91 and D93), D33 (no selling at night), D48 (Screen Time off is said), D67 and D70 (the pause), D79 and D81 (landmark mornings), D130 (a night due that didn't lock is said, as a problem), D135 (Monday's card with the lock's minutes, time, nights and why; the week's start card; Health named under last night's sleep), D137 (the time never moves with the row under it; the pill every free night, a label while anything is locked; "Not now" final, with a note that fades; confirmations that fade; "locked" for the state), D138 (Lying awake? in the state's row from bed until wake; Last 7 nights marks a night that didn't lock and one with no sleep in Health apart), D136 (each block's own pauses: the night's in the state's row, a day block's on its line, and its own pause said there), D157 (the strip's night in one sentence for VoiceOver), D155 (the sky still while a lock is on; last night's star on the row on the first morning and landmark mornings, opening Your sleep).

**Code:** `TollCore/App/HomeSnapshot.swift` (the hero, the eyebrow), `HomeSnapshot+Pill.swift` (the pill), `HomeSnapshot+Dawn.swift` (Start dawn, D123), `TonightBand.swift` (the band's rule), `TonightCard.swift` (each card's own facts), `Morning.swift` (last night, and its folded row's status), `MissedNight.swift` (a night that didn't lock), `DayTimeline*.swift`, `GapSnapshot.swift`, `TonightSky.swift` (the sky behind it all, D144: its light by the hour and its stars by the nights lit; it decides nothing on the chart); `TollFeatures/Home/` (`HomeView`, `TonightSkyView` and `TonightSkyArt` (the sky, Your sky carried down, its stars and dust kept from behind what's marked, D144), `TonightStars`, and the nebula (`TonightNebula` in TollCore: how far and when it drifts, D145; still while a lock is on, `TonightSky.locked`, D155), `HomeLayout` (where the state, its row, the band and the strip go), `HomeHero` (the state's words and its row), `TonightBandView` (the band), `LastNightBand` (last night's row), `RowStar` (its star on the first morning and landmark mornings, D155), `LastNightCard`, `TonightCardView`, `DayStrip`, `StripSnippet`, `OtherBlockLine`, `PillView`, `HomeParts`); `App/RootView.swift` (`LiveHome`: what each tap opens; a 20-second refresh and a per-minute clock).

## What the state shows

The checks run in this order (`HomeSnapshot.hero`, then the Screen Time override). Each state's glyph is named first in each box: placed by design §1.1's rule for state glyphs (small before the eyebrow with a time; alone and large without, 64 pt when nothing will block, #74), so the states tell apart with every word wiped (#74). The night's times are the lock's: bed minus the gap. Last night never takes the state's place: it is a row in Tonight's band each morning and a segment at the strip's start all day (below).

```mermaid
flowchart TD
  open(["Tonight appears, every minute, or after any change"]) --> entitled{"Free nights left, Legacy Edition, or Monthly letting nights lock (D163)?"}
  entitled -->|"no"| off["power at 64 pt: Dusk is off, and why in one sentence (HomeSnapshot.Lapse, D163): the free nights ended or Monthly ended,<br/>Turn Dusk back on (grey) over '$24.99 once, or $4.99 a month' outside the night's lock hours (D161);<br/>Apple couldn't renew Monthly, Manage subscription; Dusk couldn't check Monthly, Check again<br/>render: home-paused, home-paused-night, home-lapsed, home-billing-off, home-unchecked"]
  entitled -->|"yes"| turnedOff{"Turned off in Settings, and its end not passed (D141)?"}
  turnedOff -->|"yes"| turnedOffState["power at 64 pt: Dusk is off; Back on tomorrow at 7:15 am, Back on Wednesday, Dec 16 at 7:15 am,<br/>or Until you turn it on; once the free nights' skips are used up, "Nights off now use your free nights. N left." (D146);<br/>Turn on (grey, the state's row); last night's card still floats in the morning<br/>render: home-off-week, home-off-indefinite, home-off-skips-used"]
  turnedOffState -->|"Turn on"| turnOnCmd[(".turnOn: at once; a night in its hours locks from now (D141)")]
  turnedOff -->|"no"| nightOn{"The night's block on now?<br/>(after a change of time zone, until the end it was given, D148)"}
  nightOn -->|"yes"| pauseOpen{"The night's own pause open?"}
  pauseOpen -->|"yes"| paused["pause: Paused until …, then lock: locked until 7:00 am; Lock again<br/>render: home-pause-open"]
  pauseOpen -->|"no (another block's pause leaves it locked)"| locked["lock: Apps locked until …; You're home (or nothing with home not set); the night's pauses as dots; Pause (none of either when the night allows none)<br/>render: home-blocked, home-blocked-anywhere, home-pause-waiting"]
  locked -.->|"Only when I'm home changed tonight (held, B-3)"| lockedHeld["… · Anywhere from the next night (or Only at home from the next night)<br/>render: home-held-home"]
  nightOn -->|"no"| hasNight{"A night block with a next start?"}
  hasNight -->|"no"| noNight["moon: Your night: Set your night<br/>render: home-no-blocks"]
  hasNight -->|"yes"| awayCheck{"Home set, location Always,<br/>inside the lock's hours, not home?"}
  awayCheck -->|"yes"| away["figure.walk: Night ends at …: house: Apps lock when you're home<br/>render: home-away"]
  awayCheck -->|"no"| placeCheck{"Home set and location Always?"}
  placeCheck -->|"no: Anywhere"| anywhere["clock: Apps lock at … · N min before bed; Anywhere · apps open at 7:15 am (D140)<br/>render: home-anywhere"]
  placeCheck -->|"yes"| evening["clock: Apps lock at … · N min before bed; At home · apps open at 7:15 am,<br/>or Once you're home · apps open at 7:15 am while away (D140)<br/>render: home-evening"]
  evening -.->|"personal timing holds this week's start away from the person's own (HeldStart, #171)"| heldLine["The same, the minutes-before-bed line replaced by its reason, in label2:<br/>timing glyph · 30 min earlier this week, to learn what helps; the time doesn't move<br/>render: home-timing-held"]
  heldLine -.->|"the week settled on the insight and it still shows (HeldStart.found, #182)"| foundLine["The same line: timing glyph · 30 min earlier this week, from what Dusk found<br/>render: home-timing-settled"]
  anywhere -.->|"the same"| heldLine

  off --> stCheck
  turnedOffState --> shown
  paused --> stCheck
  locked --> stCheck
  noNight --> stCheck
  away --> stCheck
  anywhere --> stCheck
  evening --> stCheck
  stCheck{"Set up, Screen Time not allowed,<br/>and free or bought?"}
  stCheck -->|"yes"| stOff["warning triangle at 64 pt: Screen Time is off; Nothing locks tonight;<br/>Turn on with the Settings glyph (grey, the state's row); no card in the band (D161)<br/>render: home-screen-time-off"]
  stCheck -->|"no"| shown(["The state as decided above"])
```

Around the state, independent of it:
- **The big time never moves** with what's under it (D137). Below accessibility sizes `HomeLayout` places the state by its words alone (glyph, eyebrow, time and its lines), a third of the way down the room they leave, as if nothing hung under them; the state's row (the pauses, Before bed, Start dawn, Set your night, Turn Dusk back on, Screen Time's Turn on, another block's line) hangs under the words, and the band and strip keep clear of both. At accessibility sizes the words start 20 pt under the bar. So Before bed going at bed, or Start dawn arriving at the lock, moves nothing above it (`render: home-before-bed`, `home-blocked`).
- **The free-night pill** in the bar ("Night 5 of 7 free", "Last free night tonight") shows every free night, until bought, unless the state is Set your night (D137; `render: home-first-week`, `home-last-night`). While the price may show (`Selling`: nothing locked and not in the night's hours) it's a button with a chevron that opens the purchase sheet (`render: home-pill-purchase`, [purchase.md](purchase.md)); while anything is locked, Study included, or in the night's hours, away included, it's the same shape as a plain label with no chevron, and nothing opens (D33; `render: home-blocked`, `home-day`, `home-away`).
- **Lying awake?** (D138) is the before-bed capsule's place in the state's row (D137) and its glyph, from bed until wake, while the night is locked, not paused, with the helpers on: it opens the same helpers, led by the advice to get up for a while (`render: home-blocked`, `home-awake`; [before-bed.md](before-bed.md)). It sits under the pauses, never above the time.
- **Start dawn** (D123) is a quiet capsule under the state, last, from the lock until the night ends at wake, while Dawn is on and its screen isn't up, home or away (`render: home-blocked-dawn`, `home-before-bed-dawn`; [dawn.md](dawn.md)). The morning after a Dawn that something else stopped, last night's card says so (`render: home-morning-dawn-stopped`).
- **Another block on** (Study, Work, Gym, Other) is one quiet line under the state, "Study on until 5:00 pm", with that block's own pauses as dots (spoken "2 of 3 pauses left for Study") and its own Pause, whatever the state offers (`render: home-day`). At 0 left, or with none allowed, Pause is absent, not dimmed; while another block's pause is under way it waits (D-7). While its own pause is open the line reads "Study paused until 11:10 am", led by the pause glyph, with Lock again in Pause's place (`render: home-day-paused`). Two or more on: "2 blocks on until 5:00 pm" with one Pause, and the sheet's chips pick (D136).
- **The strip** is the day from wake to wake, every block on it (`render: home-evening`, `home-day`). VoiceOver reads the night in one sentence first, with the lock's own times ("Tonight, apps lock at 10:15 pm and open at 7:15 am.", `DayTimeline.summary`, D157), then "Now, …" and each segment. A lock that began in another time zone (D148) is drawn on until the end it was given, in the phone's time now: from its longest hours before that end, joined with any of its hours here that overlap it (`DayTimeline.joiningHeld`); the state says "Apps locked until" that end in the same time, and the band is the night's, never "Last night didn't lock". While the state is "Apps lock at" and last night ended within the day (it ran, was away, or had Screen Time off), last night sits at the strip's start as a faint amber stub with its moon; a tap opens last night's card in the popover (`render: home-strip-last-night`).

## Last night's card

```mermaid
flowchart TD
  ended(["The night ended at wake"]) --> facts{"It ran, was away, or had Screen Time off<br/>(not due-and-didn't-run, not after the trial)?"}
  facts -->|"no"| none(["No card, no segment: Tonight looks ahead"])
  facts -->|"yes"| strip["Last night at the strip's start, until the next lock<br/>render: home-strip-last-night"]
  facts -->|"yes"| morningCheck{"Before noon, not put away for this night,<br/>not the hour before the lock (Tonight's band)?"}
  morningCheck -->|"yes"| row["Folded to one row in the band, under any card, every time Tonight appears:<br/>moon, Last night, the outcome's glyph and words, chevron up<br/>render: home-morning, home-morning-gap, home-day"]
  morningCheck -->|"no"| strip
  row --> status{"The row's status (Morning.status)"}
  status -->|"a landmark: the 7th, 30th, 100th or 365th night that ran"| statusLandmark["30 nights. Orion is in your sky.<br/>render: home-morning-landmark"]
  status -->|"the night log has Health's sleep for it (a rev correction)"| statusAsleep["zzz: Asleep 7 h 35 m<br/>render: home-morning-asleep"]
  status -->|"it ran, with or without a break"| statusRan["lock: Locked 8 h 45 m"]
  status -->|"away"| statusAway["figure.walk: Away, nothing locked"]
  status -->|"Screen Time off"| statusOff["hourglass: Screen Time was off"]
  row --> starCheck{"The first night the lock ran, or a landmark,<br/>its star still new (Morning.newStar)?"}
  starCheck -->|"yes"| rowStar["star beside the chevron: brightens over 450 ms the first time it's shown anywhere<br/>(UserDefaults dusk.sky.seen, shared with Your sleep), else simply there<br/>render: home-morning-card, home-morning-landmark"]
  rowStar -->|"tap the star"| yourSky(["Your sleep, at the sky: the star already there<br/>(your-sleep.md)"])
  row -->|"tap the row"| card["The card, grown up from its row: Last night, OK, chevron down;<br/>Apps locked from … to …; the bar, a pause's break marked with the pause glyph; Apps open from … to …;<br/>You chose sleep over a locked app N times; Last 7 nights, a night that didn't lock with lock.slash and one<br/>with no sleep in Apple Health with heart.slash, each said under the dots when shown (D138)<br/>render: home-morning-open, home-morning-marked"]
  card -->|"tap its header"| row
  card --> sleepCheck{"Health's sleep for the night?"}
  sleepCheck -->|"yes"| asleepCard["Led by Asleep 11:20 pm – 6:55 am · 7 h 35 m, drawn as a line under the lock;<br/>Apps locked from … to … under the bar; a footnote: From Apple Health, on this phone (D135)<br/>render: home-morning-asleep-open"]
  card --> firstCheck{"The first night the lock ran, and Health not chosen?"}
  firstCheck -->|"yes"| askHealth["See how you slept, once: only this night's card<br/>render: home-morning-ask-open"]
  askHealth -->|"See how you slept"| healthSheet{{"iOS: Health's read access, sleep only"}}
  healthSheet -.->|"whatever iOS answers"| chosen[("state.json: health = true; the recent records corrected with Health's sleep")]
  chosen --> sleepCheck
  firstCheck -->|"Health chosen, nothing for the night"| healthEmpty["Apple Health has no sleep for last night; a watch adds it. (D161)<br/>render: none"]
  card -->|"OK"| seen[("state.json: lastNightSeen = the night")]
  seen --> strip
  strip -->|"tap"| popover["The same card, open, in a popover<br/>render: home-strip-last-night"]
  card -.->|"Screen Time on"| afterBed["At the card's foot: Screen time after bed, Last night, from Screen Time,<br/>and Apple's number, drawn by the report extension; Dusk never reads it<br/>render: home-morning-open"]
  card --> landmark{"A landmark?"}
  landmark -->|"yes"| landmarkLine["Inside the card: the completed shape, 30 nights. Orion is in your sky., Share<br/>render: home-morning-landmark-open"]
  landmarkLine -->|"Share"| share{{"iOS share sheet: the sky poster<br/>render: sky-share"}}

  classDef system stroke-dasharray: 5 3
  class share,healthSheet system
```

## Tonight's band

What floats between the state and the strip (`TonightBand`). Every item has a kind, and each kind has its part of the day, so kinds rarely meet. When more than one is due, one full card shows, picked by kind, and last night's folded row may sit under it, nearest the strip. Never more than two items. The band goes where it fits without moving the state (D86): 20 pt above the strip, else under the bar (not when it holds last night's row), else under the state, where the screen scrolls. Where an offer (a setup card or a flow's) and last night's row don't both fit above the strip, as on the iPhone SE, the row shows alone and the offer waits for it to go (`TonightBand.Item.waitsForRoom`, D161), so the strip stays above the tab bar; a problem, a night card and an answer never wait (`render: home-morning-landmark` on the SE).

| Kind | Items | When it may show | When it competes |
|---|---|---|---|
| 1. Problem | Screen Time off, a build that can't save, a night without its apps, a night that didn't lock (D130), location short of Always | Any time, until fixed; a night that didn't lock, from its end until the next night starts | Takes the card. Last night's row may sit under it |
| 2. Night | Before bed's card; Monday's gap card; the week's start card (D135) | Before bed's: in the gap only. Monday's: from Monday noon until Tuesday noon, while nothing is locked, the hour before the lock included. The week's start: from its draw until noon after its first night, the same way | Loses only to a problem; Monday's goes before the week's start, and says the start itself. On Tuesday morning, last night's row sits under Monday's card |
| 3. Flow | A one-time flow's card (D92) | At a calm time: nothing locked, free nights left or bought, not in the hour before the lock, not during the night | Loses to a problem or a night card, and waits a day. Last night's row may sit under it |
| 4. Setup | Home, then the heads-up, then the gap offer, then Dawn on an OLED iPhone (one at a time, D123); after the heads-up's or Dawn's Turn on, its answer once (#160); after "Not now" on any offer or flow, the note "You can find it in Settings later." (D137) | At a calm time, and only after a night has ended since setup. A confirmation ("Heads-up on", "Dawn is on") and the note have no button: each fades after `band.fadeSeconds` (6 s), or with VoiceOver running stays until Tonight is left, held in memory; the app going to the background clears them | Loses to all of the above and waits for a calm time; the answer goes before a flow or the next offer. The note comes straight after its card, in its place, losing only to a problem. Last night's row may sit under it |
| 5. Review | Last night's folded row | From the night's end until noon (a night that ended after noon, sleep in the day: 5 hours after its end, D140), until OK, never in the hour before the lock | Always the row, never the card: it sits under whichever card shows |

From 60 minutes before the lock (`TollConfig.band.nightMinutes`) until the night ends, the band belongs to the night. Before the gap, it shows at most one card about the night (Monday's). In the gap, it shows Before bed's card, or nothing. Setup offers and flows wait for tomorrow. A problem still shows: it stays until fixed.

```mermaid
flowchart TD
  band(["Tonight's band: Tonight appears, every minute, or after any change"]) --> problem{"A problem?<br/>Screen Time off, then a build that can't save,<br/>then a night without its apps, then a night that didn't lock, then apps that can't be read back on this phone (D133),<br/>then Monthly in Apple's billing grace, by day only (D163), then location"}
  problem -->|"yes: the first"| problemCard["Its note, one sentence (D161); Screen Time's only while the state says Dusk is off,<br/>since otherwise the state says it, and then no card at all<br/>render: home-read-only, home-recovered, home-morning-missed, home-apps-lost, home-billing, home-location, home-location-off"]
  problem -->|"no"| notNowCheck{"Not now just tapped on an offer or a flow? (memory, D137)"}
  notNowCheck -->|"yes"| notNowNote["gear · You can find it in Settings later., in the card's place;<br/>said to VoiceOver; fades after 6 s (with VoiceOver, stays until Tonight is left)<br/>render: home-not-now"]
  notNowCheck -->|"no"| entitled{"Free nights left, or paid for?"}
  notNowNote --> review
  entitled -->|"no"| noCard(["No card"])
  entitled -->|"yes"| gap{"In the gap: the night locked, before bed,<br/>helpers on, Before bed's card not answered?"}
  gap -->|"yes"| beforeBed["Something for the next N minutes?<br/>render: home-before-bed-card"]
  gap -->|"no"| monday{"Monday's card: the gap changed this week, unseen,<br/>still Monday's night, nothing locked?"}
  monday -->|"yes"| mondayCard["This week, apps lock 30 min before sleep;<br/>the week's nights · tonight's time · why<br/>render: home-gap-week, home-gap-week-timing, home-night-hour-monday"]
  monday -->|"no"| weekStart{"The week's start: away from the person's own, drawn since its card was answered,<br/>its first night tonight or not yet past noon, nothing locked?"}
  weekStart -->|"yes"| weekStartCard["timing glyph · This week, apps lock 60 min before sleep;<br/>the nights to Sunday · tonight's time · why · OK<br/>render: home-timing-week"]
  weekStart -->|"no"| calm{"A calm time: nothing locked, not the night,<br/>more than 60 min before the lock?"}
  calm -->|"no"| noCard
  calm -->|"yes"| answer{"The heads-up's Turn on just answered by iOS?"}
  answer -->|"allowed"| answerOn["Heads-up on, the bell's tile amber with a tick, its time; no button,<br/>said to VoiceOver, fades after 6 s (D137)<br/>render: home-heads-up-on"]
  answer -->|"refused"| answerOff["Notifications are off for Dusk, Open Settings, Turn off<br/>render: home-heads-up-denied"]
  answer -->|"no"| refusedLater{"Heads-up on, and notifications off in iOS Settings? (D133)"}
  refusedLater -->|"yes"| answerOffLater["The same card<br/>render: home-heads-up-refused"]
  refusedLater -->|"no"| dawnAnswer{"Dawn's Turn on just tapped?"}
  answerOffLater --> review
  dawnAnswer -->|"yes"| dawnOn["Dawn is on, the sunrise's tile amber with a tick, Tap Start dawn at night; no button,<br/>said to VoiceOver, fades after 6 s (D137)<br/>render: home-dawn-on"]
  dawnAnswer -->|"no"| flow{"A one-time flow due today?"}
  answerOn --> review
  answerOff --> review
  dawnOn --> review
  flow -->|"yes"| flowCard["The flow's card, the registry's first due: Fit Dusk to your sleep (once-fit-sleep.md),<br/>then Learn what helps your sleep (once-personal-timing.md)<br/>render: home-morning-flow, home-fit-card, home-timing-card"]
  flow -->|"no"| setup{"A night ended since setup, and an offer due:<br/>home, then the heads-up, then the gap offer, then Dawn (an OLED iPhone, Dawn off)?"}
  setup -->|"yes"| setupCard["Only when I'm home? · A heads-up before your night? · Lock apps 15 min before bed? · Wake to light?<br/>render: home-card, home-heads-up, home-gap-offer, home-dawn-offer"]
  setup -->|"no"| noCard

  problemCard --> review
  beforeBed --> review
  mondayCard --> review
  weekStartCard --> review
  flowCard --> review
  setupCard --> review
  noCard --> review
  review{"Last night to review: before noon, not OK'd,<br/>not in the hour before the lock?"}
  review -->|"yes"| row["Last night's row, under the card, nearest the strip<br/>render: home-morning, home-morning-card, home-morning-location, home-morning-gap-week"]
  review -->|"no"| done(["The card alone, or nothing<br/>render: home-night-hour"])
  row -->|"tap the row"| open["Last night opens upward; the card above fades out (200 ms) while it's open,<br/>and fades back when it folds<br/>render: home-morning-open, home-morning-card-open"]
  open -->|"tap its header"| row
```

What each opens: Turn on, [permissions.md](permissions.md); Change in Settings, iOS Settings; Before bed, the gap cards and the week's start card, [before-bed.md](before-bed.md); home, [set-home.md](set-home.md); the heads-up, [heads-up.md](heads-up.md). "Not now" puts an offer or a one-time flow away for good, the first time (D137), and the note in its place says Settings keeps it: home in Settings' Only when I'm home, the heads-up in Settings' Heads-up, the gap offer, Before bed's card and both flows in Settings › Sleep (its buffers, helpers and personal timing switch), Dawn in Settings › Dawn. Monday's "OK" puts away only this week's; last night's "OK" puts away only that night's row, and the strip still opens it.

### Who owns the band through a day

For a night from 10:30 pm to 7:00 am with a 30-minute gap, so the lock is at 10:00 pm. A problem can show in every stretch.

```mermaid
flowchart LR
  wake(["7:00 am<br/>the night ends"]) --> morning["7:00 am to noon<br/>Review: last night's row,<br/>under one card if one is due"]
  morning --> calm["Noon to 9:00 pm<br/>Calm: a flow or an offer;<br/>Monday's card from Monday noon"]
  calm --> hour["9:00 pm to 10:00 pm<br/>The night's hour: Monday's card only;<br/>offers wait for tomorrow"]
  hour --> gapStretch["10:00 pm to 10:30 pm<br/>The gap: Before bed's card, or nothing"]
  gapStretch --> night["10:30 pm to 7:00 am<br/>The night: nothing but a problem"]
  night --> wake2(["7:00 am"])
```

## What Tonight opens

```mermaid
flowchart LR
  tonight["Tonight<br/>render: home-evening"]
  tonight -->|"gear"| settings["Settings<br/>render: settings"]
  tonight -->|"the pill"| purchase["The purchase sheet<br/>render: home-pill-purchase"]
  tonight -->|"Dusk is off: Turn Dusk back on"| purchase
  tonight -->|"Pause (state: the night's; the other block's line: that block's)"| pause["The pause sheet, for that block<br/>render: door-choosing, door-study"]
  tonight -->|"Lock again, while paused (state or line)"| relock[("state.json: the pause ends")]
  tonight -->|"Before bed capsule"| helpers["Before bed's sheet<br/>render: before-bed"]
  tonight -->|"Lying awake?, bed to wake (D138)"| awakeHelpers["The same sheet, led by the advice to get up for a while<br/>render: home-awake"]
  tonight -->|"Start dawn, in the night's hours with Dawn on (dawn.md)"| dawnSheet["Dawn's start sheet<br/>render: dawn-start"]
  tonight -->|"Set your night"| nightEditor["Your nights editor<br/>render: block-night"]
  tonight -->|"last night, at the strip's start"| lastNightPopover["Last night's card in a popover<br/>render: home-strip-last-night"]
  tonight -->|"a segment of the strip"| snippet["A popover: name, state, hours, apps, place, Edit<br/>render: home-strip-night, home-strip-day"]
  snippet -->|"Edit"| editor["The block's editor, pushed on Tonight; Back returns to the strip<br/>render: block-edit"]
  tonight -->|"tabs"| tabs["Your sleep, Blocks<br/>render: insights, blocks"]
```

## A day through Tonight

From the lock's start to its end (the buffers included) every screen is drawn in the Night palette, whatever the appearance: black page, amber words, nothing bright filled (D166, `Palette.at`). It comes and goes at the minute, with no transition, Dusk open or not; the sheets and the door open in it too. Inside those hours Tonight's sky is the hour's warm sky or, if the founder chooses it, true black with the stars only (`sky.tonightBlackAtNight`).

```mermaid
flowchart TD
  wake(["The night ends at wake: the monitor's window end and the sweep's three wakes<br/>(1, 16 and 121 min after) reconcile; the noon wake last (D130)"]) --> morning["Apps lock at …, with last night's row in the band until noon or OK<br/>render: home-morning"]
  morning -.->|"noon, or OK"| afternoon["Apps lock at …; last night at the strip's start<br/>render: home-evening"]
  wake -.->|"last night was due and didn't run: away, Screen Time off, or no word of where the phone was"| afternoon
  wake -.->|"last night was due at home or anywhere and didn't lock, Screen Time on (D130)"| missed["Apps lock at …, with the note: Last night didn't lock, and Dusk has set it up again.<br/>until the next night starts; opening Dusk has checked the schedules<br/>render: home-morning-missed"]
  missed -.->|"the lock: the next night starts"| atHome
  afternoon -.->|"a day block starts (e.g. Study 9–5 on weekdays)"| dayLine["Apps lock at … with Study on until 5:00 pm, Study's dots, Pause; the pill a label<br/>render: home-day"]
  dayLine -->|"Pause, then its wait"| dayPaused["Apps lock at … with Study paused until 11:10 am, Lock again<br/>render: home-day-paused"]
  dayPaused -.->|"its minutes, or Lock again"| dayLine
  dayLine -.->|"the day block ends"| afternoon
  afternoon -.->|"Monday noon: each block's pauses back, last week's gap judged"| afternoon
  afternoon -.->|"60 min before the lock: the band is the night's; offers wait"| nightHour["Apps lock at …; Monday's card or nothing<br/>render: home-night-hour, home-night-hour-monday"]
  nightHour -.->|"20 min before the lock: the heads-up, if on"| nightHour
  nightHour -.->|"the lock"| atHome
  afternoon -.->|"the lock: bed minus the gap, monitor's window start; the Night palette from here (D166)"| atHome{"Home set and away?"}
  atHome -->|"away"| awayState["Night ends at …<br/>render: home-away"]
  awayState -.->|"arrives home: region event relaunches the app"| gap
  atHome -->|"home, or anywhere"| gap["Locked, in the gap: Before bed capsule, its card once<br/>render: home-before-bed, home-before-bed-card"]
  gap -.->|"bed"| night["Apps locked until 7:00 am; Lying awake? under the pauses<br/>render: home-blocked, home-blocked-black"]
  gap -->|"Pause"| pausedState["Paused until …<br/>render: home-pause-open"]
  night -->|"Pause"| pausedState
  pausedState -.->|"10 minutes, or Lock again"| night
  night -.->|"wake; the Night palette until the buffer after waking ends (D166)"| wake
  night -.->|"the last free night ends, not bought"| offState["Dusk is off this morning<br/>render: home-paused"]
  afternoon -->|"Settings › Turn Dusk off, nothing locked (D141)"| turnedOffDay["Dusk is off · Back on … or Until you turn it on · Turn on<br/>render: home-off-week, home-off-indefinite"]
  turnedOffDay -.->|"the monitor's window start: reads off, locks nothing; no heads-up, no Dawn"| turnedOffDay
  turnedOffDay -.->|"its end, by real time: the next wake ends it; hours that began while off wait for their next start"| afternoon
  turnedOffDay -->|"Turn on: at once; in the buffer after waking, the night stays off"| atHome
```

## Doubts
- **Turned off (D141) comes back on by itself without a wake of its own:** the monitor's next wake after the end (the night's window end for "Tonight" and "A week", whose ends are a lock's end) ends it, and the next window start locks. Until a reconcile runs, Tonight reads the end by the clock and shows the evening's state.
- **"Your night" with Set your night** (`home-no-blocks`) is reachable only when the night's block has no rule that starts again; onboarding can't produce that, and the editor refuses an empty schedule, so it may be unreachable outside a damaged state file. With no night block at all, the button isn't drawn (`setNight` is nil): state files always hold one (`DuskState`, D73), and a lost file comes back from the night record (#140), so that state isn't reached (#124).
- **Screen Time off replaces the state, but not while the free nights are over:** the Off state wins then (`if screenTimeOff, state.trial.entitled`). The note still shows (the note checks only `screenTimeOff`). Intended (#141): the state says the larger fact (nothing blocks until it's bought), and the note is a problem that holds until fixed (the band's rule), since after buying nothing could block with Screen Time still off.
- **Last night's card beside another block:** the card is a review, not an offer, so it floats while Study is on in the morning, with Study's line under the state (`render: home-day`). Offers still wait while any block is on.
- **The band's offers hide for any block,** not only the night: `state.isBlocking` is true while Study is on, so on a weekday at 11 am there is no offer. Intended (#141): the band's calm times say "nothing is locked", and D85 keeps every offer away while apps are locked. The pill stays then, as a label (D137).
- **A night with Screen Time off shows last night's card only if Screen Time is back on**; while it's still off, the Screen Time state replaces everything, so that night's facts aren't shown.
- **A night slept in the day** (8:00 am to 4:00 pm) is one night: its lines after noon count with it, not the next night (`NightKeys`), and its row floats 5 hours after it ends rather than never (D140). The week still turns at Monday noon, inside such a night.
- **The card floats only until noon,** as the morning card did; after that, and after OK, the strip's start is the way back to it until the next lock.
- **The row is folded each time Tonight appears** (a tab switch, or the app coming back from the background), so an open card never greets the person. OK is only in the open card: the folded row stays until noon.
- **Where the open card goes:** it grows up from its row while its bottom edge stays 20 pt above the strip. It is never taller than the room between the state and the strip (20 pt from each): past that, its header stays and its details scroll inside the card (#162; `render: home-morning-landmark-open`). Only where even the folded band can't fit there does the band go under the state and the screen scroll (D86's last place), never under the bar, so it never jumps away from its row. There, open, it keeps the folded band's room: it grows over the card's room and its details scroll inside, so nothing under it moves either (#178; `render: home-morning-card-open` at `xxxl` on the SE). A card above the row fades out while last night is open, so the open card never pushes it into the state or covers it.
- **A problem and last night's row together:** the location note, a lost night's apps or a build that can't save sit above last night's row each morning. Screen Time off is the exception: the state says so and last night isn't shown at all.
- **Monday's card on Tuesday morning:** it shows until Tuesday noon, as before, so a person who didn't open Dusk on Monday still sees it; that morning it sits over last night's row.
- **A flow's calm and the band's calm differ:** `Flows.calm` keeps the last 20 minutes before the lock quiet, the band the last 60. The band is the stricter, so a flow is never shown inside the hour; `Flows.due` may still call one due there.
