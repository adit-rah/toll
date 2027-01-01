# Tests

## What they miss
- **Something in `refresh` or `fillIn` is tested with one read of the app, and a launch makes two at once.** What one read asked for belongs to that read; an answer that can be had only once is kept by whoever got it (`MenuTapBreakerTests`).
- **A test that looks only once a tap is fully answered misses the page in between.** Call the feature's `tap`, look at the page, then carry out the steps and look again. `Screens/Tests/SetupPagesTests/BetweenTests.swift` does it.
- **Pages tested on the stand-in lock guess what the real one does.** Test them on the real one (`Screens/Tests/RealLockTests`).
- **A page is built and tested alone, and nothing in the app opens it or gives it its words.** Walk there from home (`Screens/Tests/WaysInTests`, `OfferWaysTests`). `NoWayIn.swift` lists what can't be reached.
- **A test sends what no finger does, and passes.** Every test tapped a tick, a phone sends that it was turned, and the page listened for the tap only. What a touch sends is said once, in `Promises/Sources/Pages/Sends.swift`: take `row.sends` from the page as drawn, and don't write it out.
- **The author's tests share the author's misreading.** Have someone who didn't write it try to break it, with the picture and "done when" but not the explanation.
- **A check that nobody has seen fail may never fail.** Plant the fault first. (`grep -q` in a pipe under `pipefail` once turned a match into a miss.)
- **To judge a test that was changed, put the old source back:** it must go red.
- **A message that something failed needs a test for the same tap twice.** The second always finds the first one's work done.
- **A walk that only taps never comes to what was turned off and on again,** and one over every page also comes to states people can't. Say in the test which it is.

## Running them
- **A whole package for one suite wastes minutes.** `ios/scripts/test-rules.sh <Package> --filter <Suite>`.
- **A test with a limit in real seconds fails on a busy computer.** Use made-up time. If it must count real seconds, `test-rules.sh` runs its suite by itself when the file reads `ContinuousClock` or sets `.timeLimit`; one that waits some other way says `// Timed:` (`ios/scripts/timed-tests.py`). Those run one after the other. **A plain `Task.sleep` for a fixed time isn't found by itself, so add the line.** **The same test red in every run of one branch and green on the others isn't luck:** look at what the branch added beside it.
- **A test that sleeps a fixed time and then looks is red on a busy computer, and the app is fine.** Wait for the thing itself (`Someone.until`). For what's saved, look at the file on the disk: the app's own `read()` also gives what still waits to be written. Then break the app on purpose once, to see that the test still finds it. A wait that never matches is a fixed sleep that passes: in a `#"…"#` string a value goes in with `\#( )`, and the compiler only warns.
- **A test that counts calls or ways out across everything fails when others run beside it.** Each made-up iPhone counts its own.
- **A made-up iPhone that tells files apart by their content passes what a real one wouldn't:** writing the same bytes again is a new file there. Give every write a new stamp (`Lock/Tests/LockRulesTests/SameBookAgainTests.swift`; `SharedFolderTests` for the real folder).
- **A test's own copy of the app's loop passes while the app's is broken.** Move the loop where both can run it (`Walk.carryOut`, run by the stage and by `Start/Tests/StartTests/Life/Someone.swift`).
- **A GitHub job that runs out of time says "cancelled", not "failure".** Whatever reports results must count `cancelled` and `timed_out` (`.github/workflows/nightly.yml`, job `tell`).
- **A test with a time limit that's red by itself too isn't red because the machine is busy.** Count the calls before the moment it waits for. On GitHub's Mac each takes about 0.1 s, and `OutSoonBreakerTests` was right: 10 of 13 calls weren't needed.

## Before you say it's finished
- **A task gets closed with half its list done.** Go back to the list, line by line, and report each line as done, not done or not seen.
- **Built isn't seen.** Anything on screen is done by "Done means" in [`../controls.md`](../controls.md).
- **A name moved or a number gathered, and copies are left behind.** Search every Swift file in `ios`, tests of other packages too, not only the packages you built, and the scripts that write Swift. For a number, search for the range itself: `6..<18` sat under five names. `rules (rest)` finds the test you missed, half an hour later.
- **A comparison that says everything differs may be the one that's wrong.** Compare a thing with itself first: it has to say "no difference". A saved book's text came out in another order in each run, so main differed from main.
- **When a test is changed because the code was right, look at what the test doesn't see.** That's where the next fault was: a new rule for the clock held by night and opened a daytime lock 7 hours early. Somebody else works a few cases out by hand before anyone believes it.
- **Before you gather made-up phones or helpers into one,** see whether the files are already linked into the other test target. Most are.
- **A test drawn on a Mac is red and the app on film is right.** macOS can draw a fault the app doesn't have. Film the app on the same system (the `render` workflow has iOS 26, the local Mac 27) before calling it the app's.
- **A drawn test is red only beside others, or only on GitHub's Mac.** Wait until the page is still, not for a time, and sample in points: GitHub's Mac has one pixel to a point, the local one two.
- **A test that gives up after some minutes is red once in many runs,** because it waited for its turn beside hundreds. It has to run by itself: `ios/scripts/timed-tests.py` finds a clock, a time limit and `isDoneAnyway`; anything else needs "// Timed.", and suites inside `#if` a `.timed` file in their folder.
- **A push ends the run that's going on that branch.** Put the next piece of work on another branch.
