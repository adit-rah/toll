# The lock

The rules it keeps are in [`../architecture.md`](../architecture.md), "The new lock". Read that before changing anything near it. Only the lock's owner changes `ios/Packages/Lock/Sources`.

- **Any change under `Lock/Sources` needs all 6,000 made-up lives again** (`.github/workflows/lives.yml`). `.github/lock-proven` names the tree that passed (`git rev-parse HEAD:ios/Packages/Lock/Sources`), and `merge.sh` refuses any other.
- **A page works out for itself what the lock will do, and is wrong.** Ask the lock (`LockPart.would`, its status), which answers from the code that does it.
- **Apps open and nothing is left to lock them again,** when the app ends between two calls. Get iPhone to take the timer first, then open.
- **A time read before waiting for the lock's file is hours old,** if iPhone suspended the app. Read the clock once the file is yours.
- **A time limit on waiting for the lock's file** left apps open all night, and locked in with a full disk. A look waits as long as it takes. What must not wait is the way out that asks no lock (`LockDevice/BareWayOut.swift`).
- **A call to Screen Time may never answer.** A page asks it nothing, and nothing that asks runs on the threads the app's tasks share.
- **Whether the app may lock is a call to another program too,** and at a cold start it can take seconds. A page goes by the last answer (`LastBook.access`), and a way out doesn't ask at all. Nothing is guessed before the first answer: what the file says counts, and with no file the lock isn't set up (`AccessAskedBehindTests.swift`).
- **A lock that's on keeps the length it had when the clock is set.** That's meant, also when only a wrong clock began it. A rule that ended such a lock once the clock was right again was tried and taken out: 53 lines and two saved fields, and it opened a daytime lock seven hours early. Knowing which clock is right takes a case for every small step, restart, pause and skipped lock.
- **Known and meant, so nobody needs to mend it:**
  - Another place's time for a minute, by day, where it's night: apps are locked until that night would have ended. A real flight looks the same until the time is put back, and "It's urgent" opens them.
  - Someone sets the clock to 11:30 pm at 3 pm, and right again a minute later: apps are locked until 10:30 pm, and that night has no lock. "It's urgent" opens them.
  - The clock set ahead before the night, and right again during it: that night opens early, by as much as it began early.
  - A clock that was hours slow when a night began, and put right during it: that night ends that many hours late.
  - The clock set ahead during a night, and right again after a restart within the hour or so: that night can end late, or early. The restart hides how far it went back.
  - The clock set a week back and forward again: the used "5 minutes" are there again.
  - A look that was cut off makes every look for 14 hours search for the earlier lock's shields again. It ends with those shields.
- **"Last read by anyone" isn't "last known by the page".** Other parts of the app read the lock's status too. Whoever tells a page of a change compares with what was said before iPhone was asked (`LockHere.askBehind`).
- **A tap judged by two clock times is refused after the clock changes.** Judge lateness by how long it really waited (`LockRules/AskedLate.swift`). Of two taps about one thing, the later counts.
- **A change locks someone the moment they make it,** often someone who sleeps by day. Test every change inside hours that have already begun, by day, and on both clock-change nights (`LockRules/RepeatedHour.swift`, `Lock/Tests/LockRulesTests/OtherZoneTests.swift`).
- **Made-up lives only find what they happen to meet.** Short locks in the skipped hour, a full list of timers and two programs looking at once also need cases written by hand.
- **Three watches judge the made-up lives, each by its own rules:** `MadeUpLife.swift` in Lock, and `RealWatch.swift` and `MovingLife.swift` in Proof. A new rule about when a lock ends goes into all of them, worked out by hand and not asked of the lock. Before the 6,000, run a few lives of each kind: `LIVES_FROM=0 LIVES_TO=40`, filter `RealLockTests`, in Proof.
- **A look that iPhone put to sleep in the middle of a call wakes hours later, and that one call still counts.** It can shut an app after a deletion, or delete what someone has set up since. Whatever does something a second time first asks, with the files in hand, whether it's still so (`LockDevice/LookTurn.swift`, `Lock/Tests/LockRulesTests/DeletedBesideBreakerTests.swift`).
- **Two slow looks can pass each other again and again:** each writes the book, asks on, and finds the other's book. What takes many calls goes before the writing, or after it only when apps have to be shut first (`LockRun.finish`).
- **A mark in `lock-looking` is a look that hasn't ended,** not one that was forgotten. The lock is looked at three times an hour for it, and it goes when the look ends, or after 14 hours. A test that lets hours go by first waits until no mark is left, never a number of seconds (`MenuTwiceBreakerTests.swift`).
- **Looking less often after an unfinished look holds apps past the unlock time.** Every 20 minutes is the least (`LockNumbers.mindedOften`, held by `endedAsItWakes` in `ThreeAtOnceBreakerTests.swift`).
- **Something has a way in and no way back.** The earlier lock's shields were looked for only until there was a book, so a way out that was cut off left one up for good. Whatever a way out opens, the look that goes on with it opens too: one list (`PhoneLock.everyShield`), and a test that ends it at every call (`OldShieldTests.swift`).
- **The app’s answer worked out ahead of the lock can be older than a way out,** from a widget, a shortcut or a slow reading, and the page says locked. It’s shown only while it holds apps as the lock says they’re held (`Start/LockAhead.swift`, `HeldAnswerTests`).
