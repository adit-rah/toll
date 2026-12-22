# The pause

**What it's for:** the one way out while apps are locked. Each block has its own pauses (D136): the night 3 a week unless the person changes it, a day block its own count, wait and length (by default the same). A wait that costs nothing to cancel, then that block's shield lifts for its minutes and comes back by itself; another block that's on stays locked. Back to each block's count when Monday's night starts at noon. "Lock again" in the first 2 minutes gives the pause back to its block. A block can allow none: then nothing offers a pause for it. One pause at a time, across every block. The code keeps the spec's names (`Door`, `Unlock`); people see "Pause".

**Implements:** D67 and D70 (the pause), D136 (pauses per block), D-3 (a free wait), D-4 (the 2-minute regret), D-7 (one at a time), D31 (the DeviceActivity warning is the timer), D32, D84 and D127 (the block screen's buttons and words), D142 (an app more than one block locks: no pause offered or asked), D47 (no dead ends), D75 (the sheet can be swiped away; Tonight shows the paused state), D76 (a pause of the night asked for before bed counts against the gap's week; a day block's never does), D87 (the sheet keeps one height), D159 (the pause's Live Activity, and the Lock Screen widget, which says Tonight's state).

**Code:** `TollCore/App/DoorRules.swift`, `Domain/Door.swift` (`Door`, `UnlockSupply`), `Domain/Pauses.swift` (`Block.Pauses`), `App/DuskState+Pauses.swift` (`supply`, `pausesLeft`, `isPaused`, `shownBlock`), `App/ShieldLocks.swift` (`blocksLocking`, `shieldBlock`, `lockTime`, `reconciled`, `PauseAsk`), `App/PauseChoice.swift`, `App/ShieldText.swift`; `ios/ShieldAction/ShieldActionExtension.swift`, `ios/ShieldConfig/ShieldConfigurationExtension.swift`, `ios/Monitor/DeviceActivityMonitorExtension.swift`; `TollScreenTime/ShieldAdapter.swift` (a store a block), `ScheduleAdapter.swift` (`startDoor`); `TollFeatures/Door/DoorSheet.swift`, `DoorParts.swift`, `DoorChoice.swift`; `AppModel+Intents.swift` (`showsDoor`, `doorPending`, `askDoor`, `startDoor`, `cancelDoor`, `lockDoor`, `dismissDoor`); `RootView.LiveHome` (the sheet, and what VoiceOver hears as the pause moves on: `App/PauseAnnouncement.swift`). The Lock Screen (D159): `TollCore/App/PauseActivity.swift`, `App/LockScreenLine.swift` (`LockScreenTimeline`), `TollLockScreen`, `TollData/LockScreen/LockScreenAdapter.swift`, `AppModel+LockScreen.swift`, `TollUI/LockScreen/`, `ios/Widgets/`.

Inside the night's hours the pause's sheet opens in the Night palette (D166): black under the sheet, the sheet a step up, the main button a dark amber panel (`render: door-choosing`, `door-open`).

```mermaid
flowchart TD
  shieldRead{"ShieldConfig reads state.json, coordinated or as it lies (D127): readable? which block's shield is up?"}
  shieldRead -.->|"a block on: Locked until …, why, that block's N of M pauses left"| shieldScreen{{"The block screen: Never mind, Use a pause, always in Night's words (D166)<br/>render: shield (a stand-in; device only)"}}
  shieldRead -.->|"that block allows none: … No pauses for this block., no second button"| shieldScreen
  shieldRead -.->|"read, nothing on: Locked, This app is locked., the night's count"| shieldScreen
  shieldRead -.->|"unreadable: Locked, This app is locked., no count, no dots"| shieldScreen
  shieldRead -.->|"more than one block locks it (on, not paused, D142): Locked until the last end, Study and your night both lock this app, so a pause can't open it., no second button, no dots"| shieldScreen
  shieldScreen -->|"Never mind"| tap[("ShieldAction: transitions.jsonl blockScreen; the screen closes")]
  shieldScreen -->|"Use a pause (only while that block has some left, or when it couldn't tell)"| askCheck{"ShieldAction (PauseAsk), on the state as reconciled now: more than one block surely locks the app? (a category alone: only blocks keeping nothing open in it count)"}
  askCheck -->|"no"| asked[("ShieldAction: transitions.jsonl doorAsked; state.json doorAskedAt, and doorAskedFor: the one block locking it, or none and the sheet picks")]
  askCheck -->|"yes: a screen drawn before the second block started"| deferred[("ShieldAction: transitions.jsonl doorRefused (not a pause asked); nothing asked, Dusk not opened; iOS draws the screen again (.defer)")]
  deferred -.-> shieldRead
  asked -.->|"iOS opens Dusk"| recent{"In Dusk: a block on and asked under 2 min ago?"}
  recent -->|"yes"| sheet
  recent -->|"no"| tonightOnly(["Tonight, no sheet"])

  tonightLocked["Tonight: Apps locked until …, the night's dots, Pause<br/>render: home-blocked"]
  dayLine["Tonight: Study on until 5:00 pm, Study's dots, Pause<br/>render: home-day"]
  tonightLocked -->|"Pause (hidden at 0 left, with none allowed, or while another block's pause is under way)"| askedHere[("state.json: doorAskedAt, doorAskedFor the night")]
  dayLine -->|"Pause (hidden at 0 left, with none allowed, or while another pause is under way)"| askedDay[("state.json: doorAskedAt, doorAskedFor Study")]
  askedHere --> sheet
  askedDay --> sheet

  sheet{"The sheet (PauseChoice): a pause under way? which block? some left?"}
  sheet -->|"none under way, the block has some left"| choosing["Pause Study for 10 minutes? (the night: Pause the lock …); chips with more than one block on; its dots, one dashed; its wait<br/>render: door-choosing, door-study, door-choose"]
  sheet -->|"none under way, the block has none left"| noneLeft["No pauses left · back Monday; the week's nights as dots; Study has 3 a week …<br/>render: door-none"]
  sheet -->|"no block on allows pauses"| noPauses["No pauses: The block that's on allows none.<br/>render: door-no-pauses"]
  sheet -->|"waiting"| waiting
  sheet -->|"open"| openPause
  choosing -->|"a chip"| askedChip[("state.json: doorAskedFor that block")]
  askedChip --> sheet
  noneLeft -->|"OK"| closedAsk[("state.json: doorAskedAt and doorAskedFor cleared; the sheet closes")]
  noPauses -->|"OK"| closedAsk
  choosing -->|"Not now, or swipe down"| closedAsk
  choosing -->|"Pause for 10 min"| startCheck{"That block on, allows pauses, has some left, no pause under way?"}
  startCheck -->|"no: refused"| choosing
  startCheck -->|"yes"| waitStore[("state.json: the pause for that block, its wait and minutes, waiting until now + its wait<br/>DeviceActivity 'door': its minutes + 5, at least 15, warning at its minutes")]
  waitStore --> waiting["The wait: a bar fills over the block's wait; Cancel;<br/>VoiceOver hears 'Wait started. Opens in 1 minute.' (D139)<br/>render: door-waiting"]
  waiting -->|"Cancel"| cancelled[("state.json: the pause removed; nothing spent")]
  cancelled --> tonightLocked
  waiting -.->|"the wait ends: the monitor's 'door' start, or the sheet's own timer"| opens[("reconcile: one of that block's pauses spent; its store cleared, the others kept;<br/>the night's counted in the gap's week if asked before bed")]
  opens --> openPause["10:00 left: Apps locked during Study are open until then. Other blocks stay on.; Lock again before 11:43 pm to get this pause back;<br/>VoiceOver hears 'Study paused. Apps locked during Study are open until 11:51 am.', sheet up or not (D139)<br/>render: door-open"]
  openPause -->|"Lock again, within 2 min"| returned[("state.json: the pause ends and goes back to its block")]
  openPause -.->|"2 minutes pass"| usedPause["This pause is used. Locking ends it early. Lock again<br/>render: door-open-used"]
  usedPause -->|"Lock again"| ended[("state.json: the pause ends")]
  openPause -.->|"its minutes: the monitor's 'door' warning, or the sheet's own timer"| ended
  openPause -.->|"its block ends while paused"| ended
  returned --> relocked["That block's shield back on<br/>render: home-blocked, home-day"]
  ended --> relocked
  openPause -->|"swipe down, the night's"| heroPaused["Tonight: Paused until …, then locked until 7:00 am; Lock again<br/>render: home-pause-open"]
  openPause -->|"swipe down, a day block's"| linePaused["Tonight: Study paused until 11:10 am, its dots, Lock again; the night's state as it was<br/>render: home-day-paused"]
  heroPaused -->|"Lock again"| returned
  linePaused -->|"Lock again"| returned
  waiting -->|"swipe down"| tonightWaiting["Tonight: Apps locked until …; Pause reopens the sheet on the wait<br/>render: home-pause-waiting"]
  tonightWaiting -->|"Pause"| sheet

  monday(["Monday noon (the night key): each block's spent goes back to 0"]) -.-> tonightLocked

  waitStore -.->|"Dusk in front: the app starts the pause's Live Activity, once a pause (PauseActivity)"| live{{"Lock Screen and Dynamic Island, in the wait: Apps open 11:41 pm – 11:51 pm, Pause, counting down to 11:51 (iOS's timer)<br/>render: lock-screen (drawn in the app)"}}
  opens -.->|"Dusk running (the sheet's timer, or Tonight's 20 s read): the app updates it"| liveOpen{{"Locks again at 11:51 pm, Pause, the same countdown<br/>render: lock-screen"}}
  opens -.->|"Dusk closed: unchanged, still true"| live
  cancelled -.->|"the app ends it at once"| liveGone(["No Live Activity"])
  returned -.->|"the app ends it at once"| liveGone
  ended -.->|"Dusk running: ended at once"| liveGone
  ended -.->|"Dusk closed: at its end it reads Locked again at 11:51 pm, no countdown"| liveStale{{"The stale activity<br/>render: lock-screen-ended"}}
  liveStale -.->|"the next launch or foreground ends it"| liveGone
  widget{{"Lock Screen widget: Tonight's state in one line, Apps lock at 10:30 pm, Apps open at 7:00 am, Paused until 11:51 pm, worked out ahead from state.json<br/>render: lock-screen"}}
  opens -.->|"on its timeline, Dusk closed or not"| widget

  classDef system stroke-dasharray: 5 3
  class shieldScreen,live,liveOpen,liveStale,widget system
```

The sheet closes by itself when nothing is pending any more: the block ends, or the pause ends with no new ask (`AppModel.doorPending`).

## Doubts
- **When `door-none` is reached in practice** (intended, #141): Tonight hides Pause with none left and the block screen drops its button at 0 (D47), so the "No pauses left" sheet shows only when an ask arrives with none left, for example a block screen drawn before the last pause was spent, or one that couldn't read the state (D127), or a chip changed to a block with none left. It stays as the answer to that stale ask. Worth a device check.
- **`door-no-pauses`** is reached the same way: a block screen that couldn't read the state, while every block that's on allows none.
- **Swiping the sheet away during the wait** leaves the wait running; Tonight's state shows "Apps locked until" (the pause isn't open yet), with Pause to reopen (`home-pause-waiting`). The pause is spent only when the wait ends (`DoorRules.advance`), so Pause stays while the wait runs, even if it is to spend the week's last (#124). A day block's line keeps its Pause through its own wait the same way.
- **One at a time across blocks** (D-7, D136): while Study's pause is under way the night's Pause is hidden, and the reverse. A Study pause that runs into the night's lock leaves the night locked; the night's own pause waits until Study's ends, at most its minutes.
- **A pause from before D136** (open at the upgrade) has no block: it lifts every block until its time, as it was started to, and is charged to the night, where the shared pool went.
- **Every bar of the sheet keeps one line** (#135): choosing's "Not now" has an empty room under Cancel and Lock again (`LinkRoom`, TollUI). The bar steps with its countdown once a second, with no motion of its own (design §2.5, #151). The chips' row makes every state of the sheet taller (530 pt) whenever more than one block could be paused, so it still never moves between them.
- **Two timers end a pause:** the monitor's DeviceActivity warning and the sheet's own `Task.sleep`. Each sends a reconcile, and reconcile reads the stored times, so both are safe; the transition log can show two lines for one end.
- **Why the block screen read no block on v0.2.67** (#218) isn't confirmed on the phone: a refused coordinated read is the likeliest cause, and the plain read after it the fix (D127). Device row 317 reads Console for "state unreadable".
- **The block screen can't be rendered** (Family Controls in the simulator), so its node has no scenario; its words are tested in `ShieldTextTests`, `PausesPerBlockTests`, `TwoBlocksTests` and `CategoryAskTests` and checked in `docs/device-protocol.md`.
- **An app on two blocks that are both on** (D142): no pause is offered or asked, since one pause lifts one block. Whether iOS hands the block screen an app's category when one store shields the app by name and another by its category isn't known (device row 438); if it doesn't, the screen sees only the first block and offers its pause. A pause already under way when the second block starts keeps running for the first block's other apps; the shared app locks again with the second. With a category alone (D140), the button refuses only when two blocks keeping nothing open in it lock the app; otherwise it asks for the one it can tell, or none and the sheet picks, so a button the screen drew never does nothing.
- **`.defer`** is expected to make iOS draw the block screen again from the state as it is now; device row 437 checks it.
- **The Live Activity starts with the wait, not when the apps open** (D159): iOS starts one only while Dusk is in front, and the wait can end with Dusk closed. In the wait it gives both times, "Apps open 11:41 pm – 11:51 pm", and counts to the first; it says "Locks again at" only once the app has seen the apps open. With Dusk closed at the wait's end it keeps the wait's words, which stay true. Its countdown, in both, runs from the wait's start to the apps locking again. It names no block: anyone holding the phone can read it. A pause whose block ends first gets none: nothing locks again at its end. Swiped off the Lock Screen, it isn't started again for that pause while Dusk runs (rows 571 to 581).
- **The widget can't know ahead where the phone will be:** its timeline keeps the last place iOS reported, and the app hands it a new one when that changes (a region event launches the app). It does so too when the time zone or the clock changes while it runs. The monitor never reloads it: it runs under a few megabytes and doesn't load WidgetKit. So after travel with Dusk closed, the widget can be stale until Dusk next runs or the timeline's next entry (rows 582 to 585). An edit held for the night's end (B-3) isn't a gap: the widget's own reconcile applies it at the end, as the monitor's does.
