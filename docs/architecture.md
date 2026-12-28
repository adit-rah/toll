# Architecture

Dusk has no server, but it is built like it has one: a domain that knows nothing about iOS, an application layer that decides and describes effects, adapters that talk to Apple's frameworks, and screens that only read and send intents. Each layer depends only on the ones below it.

```
 Presentation   Next, Stage        The new app's screens. TollFeatures is the root that opens them.
      │
 Application    TollCore/App      The earlier lock's commands and Reconcile. Pure: state + command + clock → new state + Effects.
      │
 Domain         TollCore/Domain   Gap, Trial, timing and their rules. Pure values.
      │
 The lock       Lock              Block, Schedule, Place, Presence, Door, Unlocks and their rules; the engine and the
                                  coordinator; the ports they need done (store, shield, schedules, log); its files.
      ▲
 Adapters       LockOnPhone       ManagedSettings, DeviceActivity and the clock; shared with extensions
                TollScreenTime    FamilyControls, and the block screen's colours and picture (UIKit drawing, D166);
                                  shared with extensions
                TollData          Ending the earlier version's location conditions (app only)
                TollCore/Persist  The App Group state file and transition log
      ▲
 Hosts          App, Monitor,     Composition roots: wire adapters into the application layer. One line of logic at most.
                ShieldAction,
                ShieldConfig
```

Rules that keep it that way:
- **Domain and Application are pure and Linux-tested.** No `Date()`, no singletons, no frameworks beyond Foundation value types. Time comes in as an argument.
- **Every change is a `Command`.** Screens, extensions and region events all send commands. `Engine.apply(command:)` changes state, then `Engine.reconcile` decides what must be true now and returns `Effects`. Only adapters perform effects.
- **Effects are data.** For example: "shield these selections", "monitor these windows", "watch these places", "append these log lines". The coordinator (`Coordinator`, shared by the app and every extension) loads state, runs the engine, saves and then sets the shield, both under the file's lock (D142), then hands the other effects to ports. Tests run the coordinator with fake ports.
- **Screens read snapshots, not state.** A rule builds what a screen shows, and it's tested. Views lay it out.
- **Extensions use the same coordinator** with the adapters they are allowed: Monitor and ShieldAction write; ShieldConfig only reads snapshots.

## Parts and walls

Dusk is being rebuilt from parts. Each is a package in `ios/Packages/` with one owner, and the parts know each other only through `Promises`: plain types and protocols, Foundation only. `StandIns` has a stand-in for each part and twelve made-up people, so a part is built and tested before the parts around it exist. A change to `Promises` is its own change, merged alone.

| Package | Owns | Must not |
|---|---|---|
| `Promises` | What the parts give each other | Hold a rule |
| `Lock` | When apps lock and unlock, tonight's one record, unlocks, all 20 timers | Know about widgets, plans, words or prices |
| `SavedFiles` | The one list of files, backups, "Delete everything" | Know what a file means |
| `Look` | Every sentence, the name, colors by job, type | Decide which sentence shows |
| `Windows` | Drawing a window at a moment | Work out a time |
| `Stage` | Drawing a page: layouts, parts, movement | Know which feature it is drawing |
| `Screens` | One target a feature: its pages and what each tap does, as data | Choose a color, a font or a movement; touch a file |
| `SleepRecord` | Reading sleep from Apple Health as nights, leaving out any whose ends aren't sure. `SleepRecordDevice` alone loads HealthKit, and `SavedFiles` to keep which time zones the phone has been in; the rules load `Foundation`, `Promises` and `Synchronization` | Write to Health, keep or send what it reads, work out usual times. Nights the plan already has stay until "Delete everything", also after Health is turned off |
| `Guess` | When someone will likely fall asleep and wake tonight, the plain guess it has to beat, and how both turned out. Pure rules that are given the nights and the date; they load `Foundation` and `Promises`. The app's keeper writes `guesses.json` once taps stop | Show anything on a page or send a message, change the plan or the lock, change a guess that's written |
| `Helps` | Which 10-day test is most worth offering next (a private order, never shown), what a finished test can plainly say, and how sure a test of some length is. Pure rules over nights, times and a few flags; they load `Foundation`, `Promises` and `Trials`. Nothing in the app loads it yet | Take anything about friends, places, apps, reasons, health answers, tasks or anyone else; show a comparison of past nights; keep anything |
| `PlanEngine` | Usual times, every line of the plan and its reason | Move the lock. It asks, and shows the answer |
| `Trials` | The 10-day tests: whose turn a day is, and the nights side by side | Say which change was better |
| `TheDay` | A gap in the calendar someone picked, and where the day went | Read more of an event than when it starts and ends |
| `Messages` | Which one message shows, and when. `SafetyCheck` alone approves one; the outbox alone sends one | Change a setting or lock an app |
| `Alarm` | Which alarms iPhone should hold, and whether it does | Read the lock. Say one is on before iPhone lists it |
| `Friends` | Who has a window up, their hour, notes | See the lock's history or the plan |
| `Voice` | Saying the words of "Play something to listen to". The only part with Apple's speech and audio | Decide a word or when it stops. Use a microphone |
| `Evening` | Free time and tomorrow's tasks: what's kept of them, and tonight's free time. `EveningDevice` alone loads Reminders | Ask the lock for anything, or run free time past it. Look into what a task says |
| `Dictation` | Turning what's said into words on the iPhone | Record, send or keep any of it |
| `PostOffice` | Sealing, sending and fetching notes. The only part that talks to a server | Send anything that isn't sealed |
| `Start` | What happens as the app opens, in order, and the parts its screens get. Its list of stand-ins | Wait on the network; be loaded by an extension |
| `Trouble` | What the app does when it breaks itself: the note about how it opened, the bare page after two openings that never got there, changes that couldn't be saved (`Keeping`), and when to say that something is wrong | Start or load any other part; send anything by itself |
| `Diary` | The app's last steps by name and time, and the report the developers' page sends. It's told from outside: around the stage, iPhone's questions and the disk. Each step goes to its own file at once, off the main thread, so it's there after a crash | Be read by anything in the app to decide something. Hold what someone typed, chose or answered, or name a page, a button or a command that isn't on its list of harmless ones. Be in a release |
| `Proof` | Made-up nights, picture comparison | Be loaded by the app |

- **`ios/scripts/check-walls.py` fails the build** when a part imports what it may not, talks to the network, approves its own message, picks a color or a movement, or asks the clock. What each may import is in its package’s `Walls` file, and a package without one fails.
- **Everything the app writes is on one list,** `SavedList` in `SavedFiles`: files, the Keychain, alarms, timers, notifications. Code that writes something new fails that package's tests until the list says what it is, how long it's kept, and whether it's in a backup or about health.
- **Changing the shape of something saved** has its own page, `docs/saved-data.md`: the test that notices, the step, the sample, and work that can wait.
- **A screen is data.** A `Feature` turns a `Snapshot` into a `Page` and a tap into `PageStep`s, with no SwiftUI. The Stage draws every page and does all the moving. So a whole flow is tested on Linux, at any hour of any night.
- **A new feature is its two folders and one file of its own** in `Screens/Features` (the format is in `Screens/Package.swift`); it edits nobody’s. The list the app reads is written from those files by `ios/scripts/write-found.sh` before anything builds, and isn’t committed; run it once before opening Xcode. `Proof`’s `Robot` then taps everything on its pages, for twelve made-up people through a day and in every state of the lock, and fails on a page with no way out, a tap that does nothing, or anything the night rules forbid. A page it opens that nobody has built goes on the list in `AllPagesTests`, which a store build needs empty.
- **Every page has a way in, and what can be turned on can be turned off.** `Screens/Tests/WaysInTests` walks from the tabs, first launch, the widget, notifications and what opens by itself. A page nothing leads to is listed there with why, and that list only gets shorter. A new situation or switch gets a row in `Ways`.
- **What only one feature keeps or understands stays in that feature:** `OwnState` holds it and `OwnCommand` carries it, so a new feature doesn't change `Promises`. What more than one part reads is a `Fact`.
- **Nothing goes to a friend between midnight and 5:00 am** by the sender's clock, a note, an answer or a new window. Its arrival would say that someone is awake.
- **A night is noon to noon** (`Night`), in the calendar it's given. `Night.span` gives a lock its unlock time, also for someone who sleeps by day. Never add 24 hours to get tomorrow, or subtract 12 to find the night: both are wrong twice a year.
- **Rules get the time and their dice.** Code that talks to iPhone sits in its own target, named `…Device` or `…OnPhone`, and holds no rule.
- **What each program may load:** the app, everything. The widget: `Widgets`, `Promises`, `SavedFiles`, `Look`, `Messages`, `Alarm`, `Windows`; it has no Screen Time permission and opens no plan: the lock and the app leave it what it needs. The monitor and the shield's buttons: `Promises` and `Lock`, nothing else. The shield also loads `Words`. `check-walls.py` reads what each imports and links, and `what-monitor-loads.sh` reads what the built monitor is made of.
- **The app's first line notes that someone is opening it,** before anything else is made or read (`Launch` in `TollFeatures`). Once the first page has stayed 5 seconds, with the main thread answering on time all along, the note says so. After two openings in a row that never got there, the next draws a page from `TroublePages` with iPhone's own type, starts nothing and changes nothing. Work added to the app's start goes after that line.
- **The app opens `Next`,** which holds the parts as they're built. A store build refuses while it, or a stand-in, is in the app (`docs/releasing.md`).

`TollCore`, `TollData` and `SleepModel`, described in the rest of this page, are what's left of the earlier app; its screens are deleted. `TollFeatures` is only the root that opens `Next` and joins the lock to the app's start. `SleepModel` is loaded by `TollCore`'s tests alone. Nothing runs the earlier lock: the first time the new one is woken on a phone that had it, it unlocks what that locked and stops its timers by name. Each package goes when the part that replaces it lands.

**The new lock** is three targets in the package `Lock`. `LockRules` is pure: every wake, whatever caused it, only means "look at the clock", and the rules say what must be shut and which timers must be running. `LockDevice` holds the thin layer over Apple's calls and the files; `LockHere` is all that a program sees of it. `LockInApp` is for the app alone: asking for Screen Time and turning what was picked into chosen apps, which would bring UIKit into the monitor. **Apps are shut only while that's written down and iPhone has taken the timer that opens them.** `LockRun` checks it in one place, at the end of every wake and every command; otherwise they open, and the status says which fault it is. With no file to read, what's shut stays shut only while iPhone still has a timer for its end. Tests run the same rules and files on a made-up iPhone that refuses timers, forgets them, is late and restarts.

**The earlier lock's code is still in the package.** The target `Lock` holds its rules, its part of the state file (`SavedLock`), the night records and the transition log; `LockOnPhone` holds its adapters and the clock. Until they're deleted:
- `DuskState` holds a `SavedLock` and is its `LockHost`: what only the old app decides (growing buffers, free nights, the reminder) happens in that protocol's hooks, in `DuskState+Lock.swift`. Without a host, `SavedLock` runs the same rules alone.
- `TollCore` and `TollScreenTime` export `Lock` and `LockOnPhone`, so older code keeps its imports. New code imports `Lock` itself.
- `state.json` stays one file, with the same keys. Its schema, migrations and fixtures stay in `TollCore`.
- **Every night record says which version of the lock wrote it** (`dusk.lock_version`). Raise `LockVersion.current` with every change to when apps lock or unlock.

## The model

```
DuskState (schema 15, one coordinated JSON file in the App Group)
├── blocks:   [Block]                     ≤ blocks.max, exactly one of kind .sleep
├── places:   [Place]                     shared by blocks; one is Home
├── presence: [PlaceID: Presence]         last word from region monitoring
├── location: .places | .scheduleOnly     decisions D8: without Always + Precise, places are ignored
├── pending:  [BlockID: BlockEdit]        an edit to an active block waits until it ends (B-3)
├── door:     Door?                       one at a time, across all blocks (D-7); its block, wait, minutes (D136)
├── supplies: [BlockID: UnlockSupply]     each block's pauses this week (D136)
├── trial:    Trial (start, purchased: Lifetime; the nights off skipped, their end, the skips' notice: D141, D146;
│                    subscription: Monthly as the app last heard it from StoreKit, D163)
├── gap:      Gap                         minutes the night locks before bed, growing or fixed (D76)
├── flows:    [id: FlowRecord]            how each one-time flow last went (#140)
├── timing:   Timing                      personal timing: chosen or not, the week's start in force (D99)
├── dawn:     Dawn                        on or off, its reminder, the latest night's run (D123)
├── headsUp:  Bool?                       the person's choice, off until made (D132)
├── offs:     [DuskOff]                   Dusk turned off from Settings: since, until, ended (D141)
└── runtime:  per-block active night and last end (B-4), clock anchor, scheduled windows,
              the next heads-up and the latest night whose heads-up came (D132),
              the clock's anchor from before it was set forward (D130)
```

- **Block:** an id, a name, a kind (sleep, study, work, gym, other: icon and default name), an optional place, a weekly schedule, the apps it blocks (an opaque selection only the Screen Time adapter can read), whether it is on, and its own pauses: a weekly count (0 is none), a wait and minutes; the night's wait and minutes are the config's (D136).
- **Weekly schedule:** rules, each a set of days and one time window. A rule's window *starts* on its days and may cross midnight. The Sleep block's "different on weekends" is simply two rules. The night is chosen and shown by the evening each night begins on, and its rules are filed on the day its sleep starts: a bed from midnight to noon is the next day's, so Thursday night at 12:30 am is on Friday and keeps the weeknights' hours (`Rule(nights:window:)`, D151).
- **Place:** a name, a centre and a radius. Blocks refer to places by id, so moving Home moves every block at Home.
- **Night:** one occurrence of the Sleep block. The trial counts nights (P-2); every block's pauses' week starts with Monday's night (D67). Other blocks have occurrences but no nights.

## The rules, generalised from the spec

- **Entitled (D163):** Lifetime bought and not revoked, or Monthly active or in Apple's billing grace, or a free night left. Nothing asks StoreKit now: the earlier version kept what it said in `trial` (`StoreReading`), and every process decides from that copy. Past Monthly's last known end, nights keep locking for `subscription.checkGraceDays` while the app hasn't heard otherwise, so a paying subscriber is never switched off on an old copy; then Dusk is Off until StoreKit is read again. When paid access ends, the moment is kept (`TrialState.accessEnded`), so a block begun before it runs to its end (D141); a refund lifts it at once.

- **Turned off (D141):** only while nothing is locked, a pause included. While it holds no block is active and a night that starts then is Off (not missed, no star, no free night, no heads-up, no Dawn); the schedules keep running. Its end is reached by real time at the next reconcile (`TurnOffRules.advance`, D130's `endsBy`), and hours that began while it held wait for their next start (B-4); "Turn on" locks what's in its hours at once.
- **Active block (B-1):** entitled (or begun before the free nights ended, which never lifts a block part way, D141), on, not turned off, inside one of its schedule's occurrences, at its place (or it has none, or location is `.scheduleOnly`), and that occurrence started after the block's last end (B-4). Occurrences are worked out on the phone's calendar as it is now; a block already on keeps the end it was given until real time reaches it, whatever the time zone says since (`Engine.held`, D148), and an occurrence of the new zone can only make that end later. That end counts as reached when it passes, so a zone further west doesn't lock the same night again, unless a night here holds it: that night continues the lock. Not held out of the free nights unless begun before they ended (a refund lifts it, D130), nor further from its end than its hours (plus an hour when the end is another zone's, or on a daylight-saving night here). A held lock's log lines, marked `heldElsewhere` by the engine, keep the night it started in (`NightKeys.Run`), so its record is one night; in one zone no line is marked and records are as before.
- **Shield:** one ManagedSettings store a block, by its place in `blocks` (`block.0` to `block.7`): each active block's apps, sites and categories, nothing in the store of a block whose pause is open (D136). iOS shields what any store shields, so an app another block that's on holds stays blocked. The store every block shared before, `sleep`, is cleared after the blocks' are set, at every apply. A block's categories leave out the apps and sites it keeps open (`.specific(categories, except:)`, `ShieldPlan.keptOpen`, D140), in its own store only. Every apply happens inside the state file's lock, after the write, so a plan from an older state never lands after a newer one (D142). An app more than one block that's on locks gets no pause from the block screen: one pause lifts one block (D142).
- **A night's key (D140):** the day its sleep starts, noon to noon. A lock that holds noon (sleep in the day) keeps its log lines through its end and the sweep's wakes with the night it started in (`NightKeys`), so the record, last night's card and the buffers' tally see one night.
- **The gap before bed (D76):** the night's stored hours are bed to wake; it runs, and is scheduled, from bed minus the gap. Each Monday at noon (the pauses' week) the week before is judged from a tally kept as it happens, at the monitor's daily noon wake if nothing reconciled earlier, so the new lock and heads-up apply that night with Dusk closed (#127): nights the lock ran, pauses started before bed, Screen Time off. A change while the night is on waits until it ends, like an edit.
- **Personal timing (D66, D99):** for a person who chose it, a start the earlier app drew with the sleep model (−30, 0 or +30 minutes from the plan, inside the buffer before sleep) is held by the engine Monday to Sunday by the night's date, putting it in force or taking it out only between nights. Every process locks with it; the monitor never links the model.
- **Edits (B-3):** edits to an active block, or to a place an active block uses, wait until that block ends. Everything else applies at once.
- **Door, shown as "Pause" (D67, D136):** one block's shield. Its block's wait, then its minutes on the clock (D31): the night's 60 s and 10 minutes, a day block's its own. It ends when its time is up, on "Lock again", or when its block ends. Each block's own weekly count (the night's 3 unless changed; 0 is none), back when Monday's night starts (noon), none carried over. One at a time across every block (D-7). Only the night's pauses count in the buffers' week (D76).
- **Limits:** iOS shields at most 50 apps and sites by name, so at most `blocks.maxApps` (40) across all blocks, as designed. At most 20 places (CLMonitor's limit). At most `schedule.maxWindows` distinct time windows, so window, sweep, door, turn and hold schedules stay under DeviceActivity's 20 activities (8 × 2 + 3).

## Scheduling

DeviceActivity only wakes the monitor; reconcile decides.
- **Window schedules:** one repeating daily schedule per distinct time window across all blocks, plus a sweep after each. On days a rule does not cover, its wakes change nothing. The sweep wakes the monitor three times: its start a minute after the window's end, its warning 15 minutes later, and its end two hours after its start, for a phone that was off through the first two (`NightEnd.sweep`, D130).
- **Turn schedule (#127):** one repeating daily interval from 12:01, every day once set up, so Monday's judgement runs at noon even with Dusk closed; the monitor then hands iOS the heads-ups at the new lock. Other days' wakes change nothing, unless a missed morning left a shield up (D130).
- **Door schedule:** one interval from the end of the wait, its minutes plus 5 and at least 15 (`door.backupMinutes`), with its warning set so it fires at the door's minutes. One for every block: one pause at a time (D136). That is the closest thing iOS offers to a timer that runs while the app is closed.
- **Hold schedule (D148):** windows wake the monitor by the wall clock, so after a change of time zone mid-lock no window ends at the lock's end. Then one non-repeating interval, `hold`, starts at that end by the wall clock (the end plus how far the clock is ahead of real time, in whole minutes), two hours long with its warning 15 minutes in, like a sweep, and wakes the monitor as a window's end does. Decided at every reconcile (`Effects.hold`, `Engine.holdWake`), dated in the zone the phone is in, started only when it differs and is still to come, and stopped when every block's end is its own window's again. Its instant is kept in `windows.json` with the hours (D149).
- **Checked by the app (D130):** the monitor's wakes hand the adapter the windows only when they change, since starting a schedule inside its interval wakes the monitor again. The app no longer hands them over at launch, so schedules iOS drops stay dropped until a wake finds them changed.
- **Off runs nothing (D130):** after the free nights, with nothing paid for (neither Lifetime nor Monthly, D163), no schedule is kept and no place is watched; paying brings them back. Turned off from Settings (D141) is the opposite: every schedule stays, so the first wake after its end brings Dusk back with the app closed, and no activity is added for it (8 × 2 + 3 stays under 20).
- **A wake that can't read the state (D130):** before the first unlock after a restart the state file can't be opened, and nothing runs. A wake after a window's end (the window's end, the sweep, the noon wake) still lifts the shield when no window Dusk registered holds now, begun on one of its days: the windows DeviceActivity names, which carry their times, together with `windows.json`, written without data protection beside the state, which gives each window its days (D149); with no activity listed, the file alone. The file is written inside the state's lock after every saved write, from the state just saved, so it never trails the state, whatever a start did. Uncertain after the end is lifted (B-4); with the windows unknown it stays, since which store is which block's can't be told without the state, and another night may be on. It stays too while the `hold` wake is still to come, kept in the same file as an instant (D148): that lock began in another time zone, and the hours by this one can't say it's over.

## Migration

Schema 1 is step 2's `SleepState`: one window, one home, one blocklist. On first load it becomes a Sleep block at a Home place with that window and those apps; presence, door, unlocks, trial and purchase carry over. Schema 2 is the blocks (D29), with fields added later without a raise, `lastNightSeen` (D91) the last; 3 adds `minReader`, `writtenBy` , `flows` and `recoveredAt`, and moves "a file without a gap is from before D76" out of a decoder default into its step (#140). Tested, from a sample of every past format.

## Data and its evolution

There's no server, so every change to what Dusk keeps happens on the phone, in four processes that ship together and read the same files (`docs/flows/data.md` lists what the earlier version kept). A build can meet a file from any earlier build, and, on TestFlight, from a later one. The rules every change follows:

- **Never lose a person.** Reading is lossy (`Lossy.swift` and `Decoding.swift`, in `Lock`): a missing key takes its default, an unknown enum value its safe fallback (a block kind is `.other`, a location mode `.scheduleOnly`, a gap mode `.fixed`), and an element that can't be read is dropped alone. Only what identifies a thing is required. A new stored type gets a decoder written with these helpers, never a synthesized one.
- **Never write over what wasn't read.** A file that's there but can't be opened (before the first unlock) is left alone, and no effect runs. A file that can't be parsed is kept as `state.unreadable-<time>.json`; one read in part, as `state.partial-<time>.json`; one at another schema, once, as `state.v<n>.json`; then the new state is written atomically. The night comes back from the latest night record (`Recovery`); the free nights' start comes back from the Keychain at the next launch. Setup shows again only when there's no record.
- **Expand, then contract.** A build that adds a field, an enum case or a key first ships readers that tolerate it; only a later build writes it. A field's meaning never changes in place: it gets a new key.
- **Bump the schema** for every change of shape or meaning, additive or not (`DuskState.schema`). Set `DuskState.minReader` to the new schema when an older build would misread what this one writes, or drop it to harm (a new enum case; a field whose loss changes behaviour). A build below a file's `minReader` reads it and never writes it: it applies no command (`CommandError.readOnly`), the shield follows the file as read, nothing is logged, schedules are left as they are, and Tonight says changes can't be saved. A file without `minReader` came from a build before #140, which writes back whatever `schema` it read: it's read as schema 2, so every step it needs still runs.
- **Add a migration step** (`Migration.steps`) for the new schema, on the JSON as written, never through today's types. A default that carries a decision belongs in a step, keyed by the schema it applies to, not in a decoder.
- **Add a fixture.** Put a file in the new format, written by the build's own encoder, in `Tests/TollCoreTests/Fixtures/state/`, list it, and move the previous newest into `past`. `StateFixtureTests` migrates every fixture to the current shape, checks what each held and round-trips it, and fails when today's encoder writes a key path the newest fixture doesn't have. Fixtures are kept forever.
- **Night records are append-only.** A line is never rewritten. Each carries `record` (its format) and `rev`; a correction is a new line for the same night with a higher `rev`, and every reader takes the highest (the app's `NightLog`, `SleepModel.ModelCache`, `datascience`'s `latest`). `model_version` comes from the bundled artifact (the monitor's from `BundledModel`, generated from it by `sync-model.sh`). Readers accept every past shape. Nights are recorded before the transition log is trimmed (`NightKeeper`), by the monitor at each sweep and by the app on opening.
- **The model state is a cache.** `model.json` holds the person's state and the artifact it was built with; when the bundled artifact differs, the app rebuilds it from the night log, so a new model needs no migration in either direction. A rebuild fixture keeps Swift and Python equal.
- **The Keychain trial start's format never changes.** An older build on another phone of the same Apple ID reads it. Anything more goes in a new account beside it. A value that can't be read is never written over and never read as "no start"; a Keychain answer other than "not found" is unknown, and nothing is written that pass.
- **The night ledger only grows** (D143), while the person keeps it: their switch off erases it everywhere and nothing is written or brought back until it's on again (D147, `LedgerSwitch`, also in the Keychain so a reinstall keeps it). Its items (`nights.<year>`, beside the trial start) are read by older builds on other phones too: a new field goes at a line's end, and a reader keeps fields it doesn't know as they were; any other change takes a new format number, and an item in a format a build can't read is never written over. A write is the union of what the item held and the night log, so no night is ever removed. Nothing from Apple Health goes in it. Its days and years are Gregorian whatever the phone's calendar, and an item is changed in place, never deleted and added again. Only the earlier app wrote it; the rules are TollCore's `NightLedger`, and `SavedFiles` reads it.
- **Platform names are formats too.** A renamed ManagedSettings store, DeviceActivity name or CLMonitor id strands the old one unless the change clears it, as `TollLeftovers` does.
- **Add a one-time flow only when a person must decide.** Everything else is a migration step.
- **Nothing leaves the phone** at any step: no network, no analytics. Kept copies and caches live in the App Group beside what they copy.

## Where things live

| Layer | Folder |
|---|---|
| The lock: values, engine, ports, files, night records | `ios/Packages/Lock/Sources/Lock/` (`Domain`, `Engine`, `Files`, `Nights`; numbers in `LockConfig.swift`) |
| The lock's adapters and the clock | `ios/Packages/Lock/Sources/LockOnPhone/` |
| Domain | `ios/Packages/TollCore/Sources/TollCore/Domain/` |
| Application | `…/TollCore/App/` (commands, the lock's host) |
| Persistence adapter | `…/TollCore/Persist/` |
| The block screen, and the lock wired to the state file | `…/TollCore/Sources/TollScreenTime/` |
| App-only adapters | `ios/Packages/TollData/` |
| Presentation | `ios/Packages/Next/`; the root in `ios/Packages/TollFeatures/` |

Package names keep the Toll prefix until the product name is final; a rename is mechanical.
