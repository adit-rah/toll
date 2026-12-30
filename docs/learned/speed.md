# Speed

- **A page turns late because it waits for every command:** each saves, may change the lock and asks Screen Time. Show the next page from what's already known, write down what was tapped, and carry it out behind.
- **The movement is mistaken for slow code.** For a page change it has been the longest part. Time the two apart before changing either.
- **A flame graph hides the wait.** The Mac's leave out time spent waiting, and `ios/scripts/profile-taps.sh` (Linux) can't see drawing. Report busy and waiting separately.
- **The main thread is held by a call to iPhone,** such as the calendar or Screen Time. None of them belongs in what draws a page (`Start/Tests/StartTests/Life/FirstPageTests.swift`).
- **A "faster opening" is within the spread.** Time launch to home at least 9 times before and after. Much of it passes before any of our code runs, so a freer main thread isn't a faster opening.
- **A simulator's number is taken for an iPhone's.** "What happened" notes on the phone how long the first page took and each stall over 50 ms; say which of the two you measured.
- **The first `Canvas` on a phone stops everything for a third of a second,** once after an install, while iPhone gets ready to draw it. A chart is plain shapes (`Stage/Sources/Stage/Charts.swift`). Only the window needs a canvas; drawn off the main thread its first frame would be missing, so it isn't.
