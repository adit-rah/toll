# Speed

- **A page that's ready is never shown, because something small between "it's read" and "tell the page" waits without a limit.** Every `await` on that way gets one (`soon` in `Start/Sources/Start`), side questions too.
- **A limit on one wait moves the trouble to whoever waits for the same file next.** With one on the lock's note, a page said "skipped" and the lock was never told. Measure what's slow first (`Diary`, "took N ms"), put limits only there, and look up every other reader and writer of that file.
- **A question that may time out is given two answers, and `?? false` turns silence into a claim** ("Your apps are unlocked."). It needs three, and only a sure one is said (`Trouble/Sources/Trouble/BareDoor.swift`).
- **A page turns late because it waits for every command:** each saves, may change the lock and asks Screen Time. Show the next page from what's already known, write down what was tapped, and carry it out behind.
- **The movement is mistaken for slow code.** For a page change it has been the longest part. Time the two apart before changing either.
- **A flame graph hides the wait.** The Mac's leave out time spent waiting, and `ios/scripts/profile-taps.sh` (Linux) can't see drawing. Report busy and waiting separately.
- **The main thread is held by a call to iPhone,** such as the calendar or Screen Time. None of them belongs in what draws a page (`Start/Tests/StartTests/Life/FirstPageTests.swift`).
- **A "faster opening" is within the spread.** Time launch to home at least 9 times before and after. Much of it passes before any of our code runs, so a freer main thread isn't a faster opening.
- **A simulator's number is taken for an iPhone's.** "What happened" notes on the phone how long the first page took and each stall over 50 ms; say which of the two you measured.
- **A page stands still once, the first time after an install, and not on later launches.** On the Mac's simulator Friends and Windows did, for 320 to 390 ms, though our own code took under 10. It fits iPhone getting ready to draw the window's `Canvas`. An update over an install doesn't bring it back (Friends, 3 of 3 on the simulator; Windows wasn't measured). Measure an install from nothing apart from later launches. Drawn off the main thread the window's first frame would be missing, so it isn't.
