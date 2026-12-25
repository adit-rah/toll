# Releasing

A TestFlight build is a `vX.Y.Z` tag on `main`. Xcode Cloud builds the tag; `ios/ci_scripts/ci_post_clone.sh` makes the tag the app's version, and the build number comes from Xcode Cloud. It also writes TestFlight's "What to test": the merged commits' first lines since the release before, at most 5 (`ios/ci_scripts/what-to-test.sh`).

## It happens by itself
When a merge to `main` changes the app (`ios/**`), the `ios` workflow builds and tests it. If that passes, the `release` workflow creates the next tag and a GitHub prerelease with generated notes, and Xcode Cloud picks the tag up. Nobody chooses a number.

- **Once a day:** Xcode Cloud's free hours are limited ([25 a month](https://developer.apple.com/xcode-cloud/get-started/)), so by itself `release` makes at most one release a day (UTC). What a later merge changed goes out the next day, at 09:23 UTC or with the day's first merge. Run the workflow by hand for another.

- **The number:** `ios/scripts/next-version.sh` adds one to the patch of the newest `vX.Y.Z` tag. Run it to see what the next release will be.
- **A minor release** (0.2.x → 0.3.0): raise `MARKETING_VERSION` in `ios/Config/Base.xcconfig` to `0.3.0` in the pull request. The next release is then `v0.3.0`, and patches count from there.
- **Drift is caught:** every `ios` run that builds checks that `Base.xcconfig` is not behind the newest tag (`next-version.sh --check`), and fails if it is.
- **Not twice:** a commit that already has a tag is not released again, nor is a commit whose app is the one the newest release has. When several merges land close together, only the newest commit on `main` is released, and it carries them all.
- **What sends a build:** a change to anything the app loads, `Next` and its parts included. A merge that only touches other packages, tests or `ios/scripts` is built and tested, and not released.
- **A document can't hide a release:** `main` is compared with its newest release, not with the push before (`.github/scripts/what-changed.sh`). A document merged right after a change to the app builds and releases that change. A document alone makes no build.

## Nothing red merges
<<<<<<< HEAD
One check decides, `gate`, from the `ios` workflow. `.github/scripts/merge.sh <branch>` moves `main` only to a commit whose gate is green and which already holds the newest `main`, so the commit that passed is the one that lands. Merge no other way. `main`'s branch protection in GitHub's settings should require `gate` too. The gate runs on `main` and on `claude/train-…` branches, which carry one or more finished branches, and passes only if everything the change can affect passed: the app's build and tests, and the sleep model's checks. Any other branch gets the rules on Linux with every push, and a compile on a Mac when its head commit says `[mac]`: the `compile` workflow, apart from `ios`, which says how it went in a commit status of that name, with the end of a failed log on `renders/compile/<branch>`. It has no gate, so it can't merge except in a train. A part that was skipped has to be one the change couldn't affect. On a branch the rules run only for the packages it changed and those that load them (`.github/scripts/packages-to-test.sh`); `main` runs every one. The Macs don't build `main` again when that exact commit already has a green gate from its train.
=======
One check decides, `gate`, from the `ios` workflow. `.github/scripts/merge.sh <branch>` moves `main` only to a commit whose gate is green and which already holds the newest `main`, so the commit that passed is the one that lands. Merge no other way. `main`'s branch protection in GitHub's settings should require `gate` too. The gate runs on `main` and on `claude/train-…` branches, which carry one or more finished branches (`.github/scripts/train.sh claude/train-<n> <branch>…` builds one, and shows who holds the Macs), and passes only if everything the change can affect passed: the app's build and tests, and the sleep model's checks. Any other branch gets the rules on Linux with every push, and a compile on a Mac when its head commit says `[mac]`. It has no gate, so it can't merge except in a train. A part that was skipped has to be one the change couldn't affect. On a branch the rules run only for the packages it changed and those that load them (`.github/scripts/packages-to-test.sh`); `main` runs every one. The Macs don't build `main` again when that exact commit already has a green gate from its train.
>>>>>>> origin/claude/pace-train

## Only founders get a build
Before it tags, `release` asks App Store Connect who TestFlight would give the build to (`xcode-cloud.py audience`). It makes no tag, so no build, unless every tester is an internal one, there are at most two, and no group has a public link. No answer counts as a no. To check by hand: Actions → **xcode-cloud** → Run workflow, tick **audience**. Letting in more people is a founder's decision and an edit to `FOUNDERS` in that script.

## Nothing unfinished reaches the App Store
There are two kinds of build.

| | Founders' build | Store build |
|---|---|---|
| Tag | `vX.Y.Z`, made by `release` | `store-vX.Y.Z`, made by a person |
| Xcode Cloud archive | TestFlight (Internal Testing Only), once that's set | TestFlight and App Store |
| Unfinished parts (`Next`, `StandIns`) | allowed | the build fails |

- **Nothing submits a build by itself.** Submitting is a founder's act, and only a store build is submitted.
- **A second lock on that door:** set every Xcode Cloud workflow that archives to *Internal Testing Only*, and Apple never accepts its builds for external testers or the App Store. While the app holds anything unfinished and one isn't set, `release` warns (`xcode-cloud.py internal`); an audience it can't read counts as not set. Only a workflow that starts on `store-` tags and nothing else may be eligible.
- **A store build checks itself:** `ci_post_clone.sh` runs `ios/scripts/check-unfinished.sh --source` for a `store-` tag, and fails the build. There is no store workflow yet.
- **By hand from Xcode** neither check runs: upload only as *TestFlight Internal Only*.

## Seeing what Xcode Cloud did
The `xcode-cloud` workflow follows each release past GitHub (`.github/scripts/xcode-cloud.py`, through the App Store Connect API). After `release` tags, it waits for Xcode Cloud's build of the tag, lists each action's result and Apple's error lines in its run summary, attaches failed actions' log bundles as the `xcode-cloud-logs` artifact, and then waits for TestFlight to process the build. The run fails when either does, so a broken release shows next to the merge that made it.

- **By hand:** GitHub → Actions → **xcode-cloud** → Run workflow, with a tag (blank is the newest). Tick **rebuild** to start a new Xcode Cloud build of that tag first, for example after fixing an App ID.
- **The key:** an App Store Connect API team key (Developer role; App Manager if starting builds is refused), kept as the repository secrets `ASC_ISSUER_ID`, `ASC_KEY_ID` and `ASC_PRIVATE_KEY` (the `.p8` file's text). Only this workflow and `release` read them, and neither runs on pull requests.
- **Signing errors** ("Automatic signing cannot update your registered bundle identifier…") are App ID settings, not code: `docs/apple-setup.md`.

## By hand
To release `main` without a change to the app (for example, to rebuild after an Xcode Cloud failure): GitHub → Actions → **release** → Run workflow. It is skipped if `main`'s newest commit is already tagged.

Don't create `v*` tags yourself: the next automatic release counts from whatever tag is newest.

## The night-condition pass
Dusk is used in the dark, often lying down, often on an old phone. Before a TestFlight build goes to anyone outside the team, someone runs it the way it's used and writes the result in `docs/device-protocol.md`, row 565, with the version (D158).

- **Conditions:** the build from TestFlight, in a dark room, at the lowest brightness, held in one hand, lying down, on the oldest phone (an iPhone 11 or SE, 2nd generation).
- **Screens:** everything the build opens, and a locked app's screen through to unlocking.
- **Notes:** anything that pulls the eye, glares (a white sheet, a bright button, a flash between screens) or waits (a tap with nothing for a moment, a screen that changes after it appears). Each note becomes a ticket before the build goes further; a pass with nothing noted says so.

## Release notes

`docs/release-notes.md` holds what changes for people in each version. A PR that changes something a person can see adds a line under its **Next**; at an App Store submission, **Next** becomes that version's What's New text.
