# Architecture

Dusk has no server, but it is built like it has one: a domain that knows nothing about iOS, an application layer that decides and describes effects, adapters that talk to Apple's frameworks, and screens that only read and send intents. Each layer depends only on the ones below it.

```
 Presentation   RunningApp, Stage,     Pages. AppRoot opens `RunningApp` and joins the lock to the app's start.
                Screens
      │
 Application    Start, and the parts   What happens as the app opens; what each part does and keeps.
      │
 The rules      Promises, LockRules,   Pure values and what follows from them.
      │         PlanEngine, …
      ▲
 Adapters       the …Device and        Screen Time, timers, Health, the calendar and the other calls to iPhone,
                …OnPhone targets       and the files.
      ▲
 Hosts          App, Monitor,          Composition roots: wire the parts together. One line of logic at most.
                ShieldAction,
                ShieldConfig, Widgets
```

Rules that keep it that way:
- **Rules are pure and Linux-tested.** No `Date()`, no singletons, no frameworks beyond Foundation value types. Time comes in as an argument.
- **Every change is a command; screens read snapshots, not state.** A rule builds what a page shows, and it's tested. Views lay it out.
- **A night is noon to noon** (`Night`), in the calendar it's given. `Night.span` gives a lock its unlock time, also for someone who sleeps by day. Never add 24 hours to get tomorrow, or subtract 12 to find the night: both are wrong twice a year.
- **Rules get the time and their dice.** Code that talks to iPhone sits in its own target, named `…Device` or `…OnPhone`, and holds no rule.
- **What each program may load:** the app, everything. The widget: `Widgets`, `Promises`, `SavedFiles`, `Look`, `Messages`, `Windows`; it has no Screen Time permission and opens no plan: the lock and the app leave it what it needs. The monitor and the shield's buttons: `Promises` and `Lock`, nothing else. The shield also loads `Words`. `check-walls.py` reads what each imports and links, and `what-monitor-loads.sh` reads what the built monitor is made of.
- **The app's first line notes that someone is opening it,** before anything else is made or read (`Launch` in `AppRoot`). Once the first page has stayed 5 seconds, with the main thread answering on time all along, the note says so. After two openings in a row that never got there, the next draws a page from `TroublePages` with iPhone's own type, starts nothing and changes nothing. Work added to the app's start goes after that line.
- **The app opens `RunningApp`,** which puts the parts together. `Next` holds what can be tried and isn't the app. A store build refuses while `Next`, a stand-in, the phone test or the developers' diary is in the app (`docs/releasing.md`).

Two things are left from the earlier app, and nothing loads either: the package `SleepModel` and the earlier lock's targets (below). On a phone that had the earlier lock, the first time the new one is woken it unlocks what that locked and stops its timers by name (`OldNames`); at its start the app takes over what was saved and takes down the old reminders (`EarlierFiles`, `Start`).

**The new lock** is three targets in the package `Lock`. `LockRules` is pure: every wake, whatever caused it, only means "look at the clock", and the rules say what must be shut and which timers must be running. `LockDevice` holds the thin layer over Apple's calls and the files; `LockHere` is all that a program sees of it. `LockInApp` is for the app alone: asking for Screen Time and turning what was picked into chosen apps, which would bring UIKit into the monitor. **Apps are shut only while that's written down and iPhone has taken the timer that opens them.** `LockRun` checks it in one place, at the end of every wake and every command; otherwise they open, and the status says which fault it is. **Apps open for a while only once iPhone has taken a timer that locks them again.** When it refuses the usual one, the lock asks for longer hours, for hours whose end is the moment, for hours without a date, and for all of them once more with the midday look stopped to make room (`LockAgainTimers`); a later look sets that one again. If it takes none of them, "I need 5 minutes" is refused, and only "It's urgent" opens all the same. Then the status says so (`hasNoTimerToLock`), home and the widget say to open the app to lock them again, every look until then asks for a timer again, and any look after the 5 minutes locks them. When the lock's book can't be read or written at that tap, a timer whose name holds the end remembers it (`WayOutMark`), or `lock-spare.json` when iPhone took no timer, and the next look that can read the book goes by that. With no file to read, what's shut stays shut only while iPhone still has a timer for its end. **A page asks Screen Time nothing.** It's another program, and slow: a page goes by the lock's file and by how the app's own last look left the phone (`LastBook`), and the phone is asked right behind it, off the main thread: the monitor may have been stopped before it wrote down what it did. If that, or a timer iPhone refuses after an answer, makes the status another one, `LockHere.whenChanged` says so. **Nothing that asks Screen Time runs on the threads the app's tasks share,** since it may never answer: each look has a thread of its own, and what's asked behind a page or after an answer has a queue, one at a time. One look at a time holds the lock's file, and the others wait for as long as it takes. **A look reads the clock once the file is its own,** since iPhone may have suspended the app while it waited. A command knows how long it really waited, by the phone's own seconds, and `AskedLate` says when that's too long: under a minute never; for a setting never; for a way out once its own time since the tap is over; for a choice about tonight once that night is over, and for chosen hours once those are; for "Lock now" after 10 minutes. "Undo" and ending an early lock are about the lock that was there at the tap, and no later one. **The way out that asks no lock** (`BareWayOut`) first leaves a small file, `lock-out`, that says which way out it was and when. It waits for nobody, and for a stuck disk only a tenth of a second. Then it asks iPhone for the timer that locks again, and opens apps as soon as that's answered, or after half a second without an answer. So wherever the app ends, there's a timer before an app is open; only when iPhone refuses it, or hasn't heard of it by then, can apps stay open until the lock is next looked at, at the latest at the unlock time. A second timer has the lock looked at a minute later. Before each call that opens an app it reads the clock and that file again: iPhone can have put the app to sleep for hours, and nothing opens apps for a way out that's over. Every look reads it before each shield it shuts and once more after, and the next look takes it into the book and sets the timer that locks again. Of two taps about the same thing the later one counts, whatever the order they're heard in; only for "use the usual times" nothing is kept that says when. The bare way out is given the same time as the lock, which is how the two are known to be one use. A look asks about one shield for each lock that's on; all 20 are opened by the ways out, a deletion, the app's first look, the timers after an unlock time, and the first look after a restart or one that was cut off. **A change that lasts, with nothing locked, is answered once it's written down and iPhone has the timer that starts the next lock;** a timer that runs once is only enough beside a daily one. The other timers are set right after, and any later look sets what's missing (`AnswerFirst`). Tests run the same rules and files on a made-up iPhone that refuses timers, forgets them, is late and restarts.

**The earlier lock's code is still in the package** `Lock`, and nothing loads it: its targets `Lock` and `LockOnPhone` go when its owner removes them.

## Data and its evolution

There's no server, so every change to what Dusk keeps happens on the phone, in programs that ship together and read the same files. A build can meet a file from any earlier build, and, on TestFlight, from a later one. How a shape is changed is in `docs/saved-data.md`. The rules every change follows:

- **Never lose a person.** A missing key takes its default, an unknown value its safe fallback, and an element that can't be read is dropped alone.
- **Never write over what wasn't read.** A file that's there but can't be opened is left alone. One that can't be read is kept beside the new one.
- **Expand, then contract.** A build that adds a field, an enum case or a key first ships readers that tolerate it; only a later build writes it. A field's meaning never changes in place: it gets a new key.
- **What the earlier version saved is only read.** `EarlierFiles` reads it, with a sample of every past shape in its tests. Its names (files, shields, timers, reminders, Keychain accounts) are listed in `EarlierNames` and are never reused.
- **Platform names are formats too.** A renamed ManagedSettings store, DeviceActivity name, notification id, intent type or widget kind strands the old one unless the change clears it.
- **Nothing leaves the phone** except a sealed note someone sends to a friend. No analytics.

## Where things live

Each part is a package in `ios/Packages/` with one owner, and its `Walls` file says what each of its targets may import. The lock is `Lock` (`LockRules`, `LockDevice`, `LockInApp`); what the app does as it opens is `Start`; the app's root is `AppRoot`; `SavedFiles` holds the files and reads the earlier version's.
