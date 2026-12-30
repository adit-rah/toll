# Dusk

An iPhone app that helps someone sleep: a plan for the evening and the morning, and tools that carry it out. The first tool is the lock: chosen apps lock at night and open in the morning. "Dusk" is a placeholder name, so it's written in one place and nowhere else.

Read `docs/now.md` first: one page on what's true today. It wins over every other document here. `docs/architecture.md` is the layering every change follows. `docs/decisions.md` is history. The design, the pictures and the reasons live in a private repo. Before you start, `docs/learned/README.md` says which learnings to read for your work, and how to add one.

**This repo is public.** Code, the words on a screen, colors and the icon belong here. Reasons, evidence, research, plans, people's names, keys and anything about the business don't: not in code, comments, commits, branches, issues or pull requests. If a private document explains your work, don't quote it or link it.

## Layout
- `ios/`: the Xcode project (`Toll.xcodeproj`): the app and its extensions, each a thin host. Everything else is in local packages under `ios/Packages/`, one per part, each with one owner. `docs/architecture.md` says what each may load.
- `datascience/`: the sleep model in Python. The app never imports it.
- `docs/privacy.md` is the source of the website's privacy page. The website has its own private repo.

## Commands
- Swift rules, Linux or Mac: `ios/scripts/test-rules.sh [Package …]`, and `ios/scripts/check-walls.py` for what a part may load. Format: `swift format --in-place --recursive ios/`.
- Sleep model: `cd datascience && uv sync --frozen && uv run pytest`. After changing it: `uv run python -m export`, then `ios/scripts/sync-model.sh`.
- SwiftUI doesn't compile on Linux. Every push runs the rules on Linux. The Macs build `main`, `claude/train-…`, and a push whose head commit says `[mac]`, which only compiles the app.
- Anything that's touched: `docs/controls.md` says how it behaves and when it's done.
- Seeing a screen: the `render` skill, `docs/renders.md`. Render only the screens you changed.

## How a change gets in
- One short branch for each piece of work, from the newest `main`: `claude/<what>`. Small, with one purpose. Merged within a day or two.
- `main` needs a green `gate`, always builds, and could go to a founder tonight. A failing test is fixed or understood, never deleted, skipped or loosened. If the rule itself changed, the commit says so.
- The app opens the package `RunningApp`. What can be tried and isn't the app is in `Next`, and a store build is refused while it, or anything unfinished, is loaded (`docs/releasing.md`).
- Work is tracked as issues with a team and a priority (`docs/teams.md`). Say what to build, when it's done, and what has to be seen on a real iPhone.
- A merge that changes the app becomes a TestFlight build by itself, for the founders only (`docs/releasing.md`). Only a store build is ever submitted, by a founder. Never create a `v*` tag or pick a version by hand.
- Commit messages say what changed for the person using the app.
- "Built" means merged and tested. "Works on an iPhone" needs a person, a phone, a version and a date.

## Rules
- **Layers:** screens send commands and read snapshots. Rules are pure and tested. Only adapters touch Apple's frameworks. No rule in a view, no framework call in a rule.
- **Nobody reads the clock.** A rule is given the time. A night belongs to the evening it starts, noon to noon.
- **The lock** knows nothing about words, prices, messages or pictures, and no feature edits it. It never unlocks without a timer that locks again, and never holds past the unlock time.
- **Locking and everything about sleep is free for good.** Only windows, the pictures, are for sale. Nothing sold says lock, unlock or block.
- **One place for each thing:** words in the words files, tunables in the config, colors, type and movement in the look files. The name is never written out.
- **Simple beats clever.** iPhone's own control first. What moves together is built as one piece. A mend that adds more than it takes away says why in its commit.
- **Colors are named for their job. Movement** is one of the 8, picked by one rule. A screen never chooses its own.
- **Saved data:** never change a format without a step that reads the old one. Never write over what couldn't be read. Every file is on the one list. No health answer goes in a backup.
- **No networking** outside the post office's folder, which carries sealed notes between friends. StoreKit is Apple's. No analytics, no crash reporting, no third-party code, no private Apple interfaces.
- **Nobody can tell from the app that a friend is awake.**
- **Words about health** are used exactly as given.
- Store no coordinates except the places someone sets.
- Files under about 300 lines. Comments say why, never what. No commented-out code. No TODO without an issue link.
- Swift 6 strict concurrency. No force unwraps outside tests. No `@unchecked Sendable` without a one-line reason.
- Accessibility is part of done: the largest text, VoiceOver, Reduce Motion, the smallest iPhone, and never color alone.

## Do not
- Add files to `project.pbxproj`: targets use synchronized folders. A new target is the only reason to edit it.
- Import anything large in an extension. The monitor has about 6 MB: the lock and nothing else.
- Write to the App Group from `ShieldConfig`, or add the App and Website Usage capability.
