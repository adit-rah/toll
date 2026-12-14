# Releasing

A TestFlight build is a `vX.Y.Z` tag on `main`. Xcode Cloud builds the tag; `ios/ci_scripts/ci_post_clone.sh` makes the tag the app's version, and the build number comes from Xcode Cloud.

## It happens by itself
When a merge to `main` changes the app (`ios/**`), the `ios` workflow builds and tests it. If that passes, the `release` workflow creates the next tag and a GitHub prerelease with generated notes, and Xcode Cloud picks the tag up. Nobody chooses a number.

- **The number:** `ios/scripts/next-version.sh` adds one to the patch of the newest `vX.Y.Z` tag. Run it to see what the next release will be.
- **A minor release** (0.2.x → 0.3.0): raise `MARKETING_VERSION` in `ios/Config/Base.xcconfig` to `0.3.0` in the pull request. The next release is then `v0.3.0`, and patches count from there.
- **Drift is caught:** every `ios` run checks that `Base.xcconfig` is not behind the newest tag (`next-version.sh --check`), and fails if it is.
- **Not twice:** a commit that already has a tag is not released again. When several merges land close together, only the newest commit on `main` is released.
- **Docs-only merges** don't run `ios`, so they make no build.
- **A new target** (an extension) brings a new bundle id. Xcode Cloud signs every target in the archive, so the id must be registered in the developer account with its capabilities before the merge, or every release fails until it is (`docs/apple-setup.md`; the widget extension, D159).

## Seeing what Xcode Cloud did
The `xcode-cloud` workflow follows each release past GitHub (`.github/scripts/xcode-cloud.py`, through the App Store Connect API). After `release` tags, it waits for Xcode Cloud's build of the tag, lists each action's result and Apple's error lines in its run summary, attaches failed actions' log bundles as the `xcode-cloud-logs` artifact, and then waits for TestFlight to process the build. The run fails when either does, so a broken release shows next to the merge that made it.

- **By hand:** GitHub → Actions → **xcode-cloud** → Run workflow, with a tag (blank is the newest). Tick **rebuild** to start a new Xcode Cloud build of that tag first, for example after fixing an App ID.
- **The key:** an App Store Connect API team key (Developer role; App Manager if starting builds is refused), kept as the repository secrets `ASC_ISSUER_ID`, `ASC_KEY_ID` and `ASC_PRIVATE_KEY` (the `.p8` file's text). Only this workflow reads them, and it never runs on pull requests.
- **Signing errors** ("Automatic signing cannot update your registered bundle identifier…") are App ID settings, not code: `docs/apple-setup.md`.

## By hand
To release `main` without a change to the app (for example, to rebuild after an Xcode Cloud failure): GitHub → Actions → **release** → Run workflow. It is skipped if `main`'s newest commit is already tagged.

Don't create `v*` tags yourself: the next automatic release counts from whatever tag is newest.

## Release notes

`docs/release-notes.md` holds what changes for people in each version. A PR that changes something a person can see adds a line under its **Next**; at an App Store submission, **Next** becomes that version's What's New text.
