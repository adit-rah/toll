# Tests

## What they miss
- **A test that looks only once a tap is fully answered misses the page in between.** Call the feature's `tap`, look at the page, then carry out the steps and look again. `Screens/Tests/SetupPagesTests/BetweenTests.swift` does it.
- **Pages tested on the stand-in lock guess what the real one does.** Test them on the real one (`Screens/Tests/RealLockTests`).
- **A page is built and tested alone, and nothing in the app opens it or gives it its words.** Walk there from home (`Screens/Tests/WaysInTests`, `OfferWaysTests`). `NoWayIn.swift` lists what can't be reached.
- **The author's tests share the author's misreading.** Have someone who didn't write it try to break it, with the picture and "done when" but not the explanation.
- **A check that nobody has seen fail may never fail.** Plant the fault first. (`grep -q` in a pipe under `pipefail` once turned a match into a miss.)

## Running them
- **`ios/scripts/test-rules.sh <Package> --filter X` doesn't filter.** Every word is taken as a package: all of `<Package>` runs, then `--filter` and `X` fail. For one suite:
  `swift test -j 2 --manifest-cache none --package-path ios/Packages/<Package> --filter <Suite>`
  For `Lock`, `Screens`, `Windows` and `Proof` add `-c release -Xswiftc -enable-testing`. After adding a page's files, run `ios/scripts/write-found.sh` first.
- **A test with a limit in real seconds fails on a busy computer.** Use made-up time. If it must count real seconds, add it to the `alone` list in `test-rules.sh`.
- **A test that counts calls or ways out across everything fails when others run beside it.** Each made-up iPhone counts its own.
- **A made-up iPhone that tells files apart by their content passes what a real one wouldn't:** writing the same bytes again is a new file there. Give every write a new stamp (`Lock/Tests/LockRulesTests/SameBookAgainTests.swift`, on `claude/lock-numbers` until it's merged; `SharedFolderTests` for the real folder).
- **A GitHub job that runs out of time says "cancelled", not "failure".** Whatever reports results must count `cancelled` and `timed_out` (`.github/workflows/nightly.yml`, job `tell`).

## Before you say it's finished
- **A task gets closed with half its list done.** Go back to the list, line by line, and report each line as done, not done or not seen.
- **Built isn't seen.** Anything on screen is done by "Done means" in [`../controls.md`](../controls.md).
