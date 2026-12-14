# Toll (sleep pivot)

iPhone app: buy back your sleep. When the user is home inside their sleep window, the apps on their blocklist are blocked; one scarce door lets one app through. Seven nights free, then one purchase. No backend. `docs/sleep-pivot-mvp.md` is the source of truth as amended by `docs/decisions.md` (multiple blocks, D29 onward); `docs/architecture.md` is the layering every change follows; `docs/design.md` carries the visual and motion rules. Decisions, findings and spec conflicts go in `docs/decisions.md`; add yours there. This repo is public, which is deliberate, so anyone can check that nothing leaves the phone. Strategy is not public: the thesis, the evidence and insights ledgers, product and competitor research, and their tickets go in the private repo `adit-rah/docs`, under `dusk/`. Don't put any of them here, in code comments, commits, PRs or issues.

## Layout
- `ios/` — Xcode project (`Toll.xcodeproj`) with six targets: `App/`, `ShieldConfig/`, `ShieldAction/`, `Monitor/`, `Report/` (Apple's screen time after bed, drawn inside the app; #65), `Widgets/` (the Lock Screen widget and the pause's Live Activity; D159). All logic lives in local packages under `ios/Packages/`:
  - `TollCore` — config, copy, pure logic. Linux-testable. Product `TollScreenTime` = Screen Time glue shared with the extensions; `TollLockScreen` = the Live Activity's type, shared by the app and `Widgets/` (D159).
  - `TollData` — app-only services: Keychain, location, StoreKit. Never imported by extensions.
  - `TollUI` — tokens and components. `TollFeatures` — one folder per screen.
  - `SleepModel` — the sleep model's phone half: pure Swift, reads the exported artifact (decisions D52).
- The website lives in its own private repo; `docs/privacy.md` here is its privacy page's source (`docs/site.md`).
- `datascience/` — the sleep model in Python: reference, simulator, replay, export. Never imported by the app (`datascience/README.md`).

## Commands
- Swift core on Linux or macOS: `swift test --package-path ios/Packages/TollCore`. Format: `swift format --in-place --recursive ios/`.
- Sleep model: `cd datascience && uv run pytest`; after changing the model, `uv run python -m export` then `ios/scripts/sync-model.sh`, and `swift test --package-path ios/Packages/SleepModel`.
- App build (macOS): `xcodebuild build -project ios/Toll.xcodeproj -scheme Toll -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO`. CI does this on every push (`.github/workflows/ios.yml`).
- Seeing a screen. In a cloud session: dispatch `render.yml` with only the scenarios you changed (or push with `[render]`, or `[render light ax5]`, in the commit message), then run `ios/scripts/fetch-renders.sh` in the background and read the PNGs and `ui.json` it unpacks into `build/renders/`. Details: `docs/renders.md` (or the `render` skill). On a Mac: `docs/local-mac.md`.

## Tracking work
Every piece of work is a GitHub issue labelled with its team (`team:software-engineering`, `team:design`, `team:data-science`, `team:product`, `team:qa`) and a priority (`P0`–`P3`); `docs/teams.md` says what each owns and how a ticket moves. Write tickets so the team can start cold. When a PR leaves something undone, file it as a new ticket and close the original. A PR that changes a flow updates its chart in `docs/flows/` (its README says which folders each chart covers).

## Releasing
A build for a phone is a `vX.Y.Z` tag on `main`, and it is made for you: when a merge to `main` that changes `ios/**` passes CI, the `release` workflow tags the next version (`ios/scripts/next-version.sh`) and Xcode Cloud sends it to TestFlight (`docs/releasing.md`). Never pick a version number or create a tag by hand. For a minor release, raise `MARKETING_VERSION` in `ios/Config/Base.xcconfig` (0.2.0 → 0.3.0) in the pull request; patches count up from the tags. After merging, tell the person which version the merge will become (`ios/scripts/next-version.sh` on `main`).

## Rules
- Layers (`docs/architecture.md`): screens send commands and read snapshots; rules live in pure TollCore `Domain`/`App` and are tested; only adapters touch Apple frameworks. No rule in a view, no framework call in the domain.
- Tunables only in `TollConfig.swift`, with spec §10 defaults. User-facing strings only in `Copy.swift` (the one file allowed past 300 lines); match spec §7 exactly. Info.plist purpose strings are the exception.
- Name things by spec §3 terms: `SleepWindow`, `Home`, `Block`, `Blocklist` (decisions D27), `Door`, `Unlock`, `Night`. Cite rule ids (B-1, D-4, P-2…) in commits.
- Files under ~300 lines; split by feature. Comments say why, never what. No file headers, no commented-out code, no TODO without an issue link.
- Tests only where spec §11 says, in `TollCore` (Swift Testing). No UI or snapshot tests. Device behaviour goes in `docs/device-protocol.md`.
- Swift 6 strict concurrency. No force unwraps outside tests. No `@unchecked Sendable` without a one-line reason.
- Accessibility is part of done: Dynamic Type to AX5, VoiceOver labels per design §4, never colour alone.
- Motion only from design §2.5; if a transition is not in that table there is none.

## Do not
- Add files to `project.pbxproj`. Targets use synchronized folders: drop a `.swift` file in the folder and it builds.
- Import `TollData` or anything large in an extension, the report included (the monitor has ~6 MB).
- Write to the App Group from `ShieldConfig` (ignored on device, review risk), use private APIs, or add the App and Website Usage capability.
- Add networking beyond StoreKit, analytics, crash reporting or any third-party code (spec §9).
- Store coordinates other than the home point (spec §9).

## Branches
One branch per build step, `claude/sleep-s<N>-<name>`, stacked in spec §12 order, one pull request each (decisions D3).
