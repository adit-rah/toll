# Architecture

Built as if it had a server: rules that know nothing about iOS, thin layers over Apple's frameworks, and screens that only send commands and read snapshots. Each layer depends only on the ones below it.

```
 Screens    Screens, Stage                  Pages as data, and the one thing that draws them.
     |
 Rules      LockRules, PlanEngine,          Pure and Linux-tested. Time comes in as an argument.
            Messages, SavedFiles, Start
     |
 Promises                                   The plain types and protocols the parts share.
     ^
 Adapters   ...Device and ...OnPhone        Apple's calls, files and the clock. No rule.
     ^
 Hosts      App, Monitor, ShieldAction,     They wire the parts together. One line of logic at most.
            ShieldConfig, TollFeatures
```

## Parts and walls

Each is a package in `ios/Packages/` with one owner, and the parts know each other only through `Promises`: plain types and protocols, Foundation only. `StandIns` has a stand-in for each part and twelve made-up people, so a part is built and tested before the parts around it exist. A change to `Promises` is its own change, merged alone.

| Package | Owns | Must not |
|---|---|---|
| `Promises` | What the parts give each other | Hold a rule |
| `Lock` | When apps lock and unlock, tonight's one record, unlocks, all 20 timers | Know about widgets, plans, words or prices |
| `SavedFiles` | The one list of files, backups, "Delete everything" | Know what a file means |
| `Look` | Every sentence, the name, colors by job, type | Decide which sentence shows |
| `Windows` | Drawing a window at a moment | Work out a time |
| `Stage` | Drawing a page: layouts, parts, movement | Know which feature it is drawing |
| `Screens` | One target a feature: its pages and what each tap does, as data | Choose a color, a font or a movement; touch a file |
| `PlanEngine` | Usual times, every line of the plan and its reason | Move the lock. It asks, and shows the answer |
| `Messages` | Which one message shows, and when. `SafetyCheck` alone approves one; the outbox alone sends one | Change a setting or lock an app |
| `Friends` | Who has a window up, their hour, notes | See the lock's history or the plan |
| `PostOffice` | Sealing, sending and fetching notes. The only part that talks to a server | Send anything that isn't sealed |
| `Start` | What happens as the app opens, in order, and the parts its screens get. Its list of stand-ins | Wait on the network; be loaded by an extension |
| `Proof` | Made-up nights, picture comparison | Be loaded by the app |

- **`ios/scripts/check-walls.py` fails the build** when a part imports what it may not, talks to the network, approves its own message, picks a color or a movement, or asks the clock. A new package fails until it says there what it may import.
- **Everything the app writes is on one list,** `SavedList` in `SavedFiles`: files, the Keychain, alarms, timers, notifications. Code that writes something new fails that package's tests until the list says what it is, how long it's kept, and whether it's in a backup or about health.
- **A screen is data.** A `Feature` turns a `Snapshot` into a `Page` and a tap into `PageStep`s, with no SwiftUI. The Stage draws every page and does all the moving. So a whole flow is tested on Linux, at any hour of any night.
- **A new feature is one line in `Screens/Package.swift`, one in `AllPages`, and two folders.** `Proof`’s `Robot` then taps everything on its pages, for twelve made-up people through a day and in every state of the lock, and fails on a page with no way out, a tap that does nothing, or anything the night rules forbid. A page it opens that nobody has built goes on the list in `AllPagesTests`, which a store build needs empty.
- **What only one feature keeps or understands stays in that feature:** `OwnState` holds it and `OwnCommand` carries it, so a new feature doesn't change `Promises`. What more than one part reads is a `Fact`.
- **Nothing goes to a friend between midnight and 5:00 am** by the sender's clock, a note, an answer or a new window. Its arrival would say that someone is awake.
- **A night is noon to noon** (`Night`), in the calendar it's given. `Night.span` gives a lock its unlock time, also for someone who sleeps by day. Never add 24 hours to get tomorrow, or subtract 12 to find the night: both are wrong twice a year.
- **Rules get the time and their dice.** Code that talks to iPhone sits in its own target, named `…Device` or `…OnPhone`, and holds no rule.
- **What each program may load:** the app, everything. The widget: `Promises`, `SavedFiles`, `Look`, `Messages`, `Windows`; it has no Screen Time permission. The monitor and the shield's buttons: `Promises` and `Lock`, nothing else. The shield also loads `Words`. `check-walls.py` reads what each imports and links, and `what-monitor-loads.sh` reads what the built monitor is made of.
- **The app opens `Next`,** which holds the parts as they're built. A store build refuses while it, or a stand-in, is in the app (`docs/releasing.md`).

`TollFeatures` is only the root that opens `Next` and joins the lock to the app's start. `SleepModel` is the earlier app's sleep model in Swift: nothing loads it.

**The lock** is three targets in the package `Lock`. `LockRules` is pure: every wake, whatever caused it, only means "look at the clock", and the rules say what must be shut and which timers must be running. `LockDevice` holds the thin layer over Apple's calls and the files; `LockHere` is all that a program sees of it. `LockInApp` is for the app alone: asking for Screen Time and turning what was picked into chosen apps, which would bring UIKit into the monitor. **Apps are shut only while that's written down and iPhone has taken the timer that opens them.** `LockRun` checks it in one place, at the end of every wake and every command; otherwise they open, and the status says which fault it is. With no file to read, what's shut stays shut only while iPhone still has a timer for its end. Tests run the same rules and files on a made-up iPhone that refuses timers, forgets them, is late and restarts.

The first time the lock is woken on a phone that had the earlier one, it unlocks what that locked and stops its timers by name.

## Data and its evolution

There's no server, so every change to what's kept happens on the phone, in programs that ship together and read the same files. A build can meet a file from any earlier build and, on TestFlight, from a later one. `docs/flows/data.md` lists what the earlier version kept, and `SavedFiles` reads it (`EarlierFiles`, with a sample of every past shape).

- **Never lose a person.** A missing key takes its default, an unknown value its safe fallback, and an entry that can't be read is dropped alone.
- **Never write over what wasn't read.** A file that's there but can't be opened is left alone.
- **Expand, then contract.** A build that adds a field or a case first ships readers that tolerate it; only a later build writes it. A field's meaning never changes in place: it gets a new key.
- **A changed format gets a step that reads the old one,** and a sample of the old shape in the tests.
- **Night records are append-only.** A correction is a new line for the same night with a higher `rev`, and every reader takes the highest.
- **What the earlier version put in the Keychain keeps its format.** An older build on another phone of the same Apple ID reads it.
- **Platform names are formats too.** A renamed shield store or timer name strands the old one unless the change clears it.

Package names keep the Toll prefix until the product name is final.
