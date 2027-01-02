# Renders

How an agent sees the app. On a Mac, render locally: `docs/local-mac.md`. In a cloud session (Linux, no Mac), a GitHub macOS runner builds Toll for a simulator, opens each demo scenario, and pushes what it saw to the branch `renders/<branch>`.

## Quick start (cloud)
1. Push your change. Then either dispatch `render.yml` on your branch with `scenarios` set to just the screens you touched (GitHub `actions_run_trigger`, method `run_workflow`, ref = your branch), or push a commit whose message contains `[render]` to render every screen (`[render light ax5]` picks the variants). Dispatch needs `render.yml` on `main`; before that, use the commit message.
2. Run `ios/scripts/fetch-renders.sh` with `run_in_background`. It waits for the renders of `HEAD`, unpacks them into `build/renders/` and prints the index. It needs only git.
3. Read `build/renders/<variant>/<scenario>/screen.png`, and `ui.json` beside it.

`timings.txt` says where each run's time went.

Runs wait their turn: pictures and experiments take 2 of the 5 Macs at most. A newer run of your branch replaces the older one. A new workflow with a Mac job of its own joins a line too (`render.yml` shows how; `.github/scripts/test-mac-lanes.sh` checks).

## What comes back
| File | What it is |
|---|---|
| `README.md` | Index: commit, Xcode, device, and every screenshot in a table. A build failure or a run that stopped early says so here |
| `<variant>/<scenario>/screen.png` | Screenshot, half size (600 px wide). A dispatch with `full_size` set (`FULL_SIZE=1` locally) keeps the simulator's pixels instead: 1206 × 2622 on the newest iPhone N, and App Store Connect's 6.9" size, 1320 × 2868, with `device` set to `iPhone 17 Pro Max` |
| `<variant>/<scenario>/ui.json` | Accessibility tree from `axe describe-ui`: label, value, traits and frame of every element. Read it for VoiceOver labels , truncated text, and what is actually on screen |
| `<variant>/<scenario>/log.txt` | The app's OSLog lines for that launch (subsystem `com.advan.toll`) |
| `<variant>/<scenario>/launch.txt` | What `simctl` said when installing and opening the app; read it when a screenshot shows the home screen |
| `<variant>/<scenario>/steps.txt` | Output of the AXe steps, when the scenario had any |
| `<variant>/<scenario>/*.ips` | A crash report, if the app crashed |
| `timings.txt` | Each screen's seconds, then the totals |

## Scenarios
`NextRoot` (`ios/Packages/Next`) draws them: a debug or release build reads `-TollDemo new-<what>`. The default list is `ALL` in `ios/scripts/render.sh`.

| Scenario | Opens on |
|---|---|
| `new-list` | The first page |
| `new-lock` | The stand-in lock |
| `new-bare` · `new-bare-open` | The page after two openings that failed, with apps locked or not |
| `new-page-<id>` | Any page a feature draws, over stand-ins. After the id, any of a person (`night-owl`), an hour (`0114`), a lock state (`locked`, `new`; all in `Scenario.State`) and how things stand with friends (`joining`, `hung`, `busy`; all in `Scenario.FriendsState`), each behind a `+`, such as `new-page-tonight+night-owl+0114+locked` |
| `new-runs-page-<id>` | The same page, going on from its hour instead of standing still. Film it to see the smoke, a cloud or a bird |
| `new-page-<id>+none-left` | Locked, with no 5-minute unlocks left this week |
| `new-page-<id>+health-yes` · `+health-unsure` · `+health-skip` | Someone who gave that answer to the health question. All three count as yes. With none of them, nobody has asked |
| `new-page-<id>+not-saved` · `+file-lost` · `+crashed` | A phone with that trouble, for `snag` and `what-happened` |
| `new-type` | The tight type styles, two lines each |
| `new-window-<window>-<time>` | One window (`roofs`, `sea`, `plain`) at a time such as `2030` |
| `new-window-widgets` · `new-window-friends` | Windows at widget sizes, and as friends see them |

Each stands still on a fixed evening in December, so two renders match, and ends nothing.

A screen behind a tap is a scenario plus AXe steps, one per line of the `scenarios` input (or the `SCENARIOS` variable locally):
```
new-list: tap --label "<a row>" --wait-timeout 5
new-type: gesture scroll-down; gesture scroll-down
```
A `tap --label` may give just the start of a label, up to its first full stop or comma, with a straight or a curly apostrophe: `tap --label "It's urgent"` finds "It’s urgent, Unlocks now". A refused step is sent again, twice; one that still fails says so beside its picture in `README.md`, and the picture is then the page as it was before. A night page that has faded to black is brought back before the next step, and `wait <seconds>` is a step.

The runner's AXe is held at 2.2.0 (`render.yml`): 2.3.0 refused every input. On a Mac, use 2.2.0 from AXe's releases rather than Homebrew's newest.

Steps are AXe commands without `axe` and `--udid` (`tap --label`, `tap --id`, `gesture scroll-up|down`, `type 'text'`, `swipe …`). Where `gesture scroll-down` doesn't move a page, repeat `swipe --start-x 200 --start-y 440 --end-x 200 --end-y 90 --duration 0.15`; each swipe takes about 20 s on the runner, so split long lines across dispatches. Find labels in a scenario's `ui.json`. For a state no tap reaches, add a scenario.

Variants: `light`, `dark`, `ax5` (largest Dynamic Type), `dark-ax5` and `xxxl` (the largest size below the accessibility sizes). The device is the newest "iPhone N" unless a dispatch names another in `device` (`RENDER_DEVICE` locally), such as `iPhone SE (3rd generation)` for the smallest screen; each run replaces the branch's renders, so fetch one device's before dispatching the next. Pushes render `light`; ask for `ax5` (and `dark` for colour) whenever a change touches layout or type.

## How it works, and why it takes the time it does
- **Runner.** GitHub's free macOS runner (3 cores). The app is compiled first and the simulator booted after: side by side, the compile took three times as long. When `ios` has already built the same commit, its app is taken, nothing is compiled, and the simulator boots from the start. `main` keeps AXe's archive cached, checked against its checksum on every run.
- **Build.** Debug, arm64 simulator, no index store, the flags of the `ios` workflow. A build cache restored from `main` was tried and measured: it saved what restoring it cost, so it is not used.
- **One launch for each variant.** Every scene with no steps and no motion is shown by one running app (`-TollDemo new-walk`, `RenderWalk.swift`): the script writes the next scene's name into the app's temporary folder, and the app says `drawn` once two of its own pictures of the window match. The script then takes one screenshot and one tree. A scene that's never drawn, or drawn blank, gets a launch of its own, so what's wrong with it costs no other.
- **A launch of its own** for a scene with steps or motion, for `new-list` and the phone test, which write files, and after a failed walk: a fresh install, captured once its accessibility tree has content and reads the same twice in a row and the picture has stopped changing (each at most `SETTLE`, 12 s). Blank means the picture is one colour, whatever the tree says. A blank screen, or an empty tree, is tried once more. Still blank, `README.md` says it failed, and the picture is kept as `blank.png`.
- **Nothing to read.** A picture whose tree stays empty is published and marked: VoiceOver may be silent there. Its `ax.txt` has the app's CPU use and a sample of its threads, to tell a busy app from a slow simulator.
- **Timings.** `timings.txt` ends with the totals: compile, boot, pages and seconds a page.

## What it cannot show
- Real app names and icons: picker tokens do not exist in the simulator.
- The block screen, the picker, region monitoring, and anything else that needs Family Controls or a real location. Those are in `docs/device-protocol.md`.

## Looks
`SCENARIOS=looks` (`--scenarios looks` with `ask-mac.sh`) draws the set in `ios/scripts/looks.txt` on the iPhone 15 and the smallest iPhone, and the lines marked `big` at the largest text too. It takes no `VARIANTS` or `device`. Run it on the commit before a change to how pages look and on the one after: the two have the same folders (`iphone`, `iphone-largest`, `smallest`, `smallest-largest`). A part on no page of the set fails `LooksTests` (`TryPages`).

`SCENARIOS=one-look` draws `ios/scripts/one-look.txt` the same way: every page of the app, each with the person, hour and state it's judged by. Its `view ` lines, the evening, sunset and sunrise in each view, are drawn on the iPhone 15 only.

A scenario can also set the moment (`Scenario+Moment.swift`): `+on-1221` (the evening), `+asleep-2330`, `+window-sea`, `+screen-time`, `+just-lock`, `+one-used`, `+measured-22`, `+later-weekends` (Friday and Saturday an hour later), `+snowy` (snow on the roofs in winter); with friends `+named`, on the shop `+earning`, on Tonight `+review-ready`, and `+nights-shown` for the Sleep tab.

## Motion
A still can't show a pop or a stutter, so a scenario line can also be filmed. Mark it `motion`:
```
motion new-list: tap --id <an element>
motion new-list: tap -x 150 -y 645; wait 1.5; tap -x 150 -y 465
```
- **What the runner does.** It opens the scenario and waits for it to settle as for a still, starts `xcrun simctl io <udid> recordVideo --codec=h264`, runs the steps back to back (no settling between them; `wait <seconds>` is a step), waits 1.5 s, and stops the recording with SIGINT so the file is finalised. Then it takes the usual screenshot and tree.
- **What comes back,** beside `screen.png`: `motion.mp4`, and `motion.txt`, each step's start in seconds from the recording's start. `fetch-renders.sh` lists the videos after the index. A motion line runs in every variant asked for, so dispatch motion lines with one variant.
- **Steps are slow.** Each AXe command takes 2–3 s on the runner and they run one at a time (a second one waits, or fails with "Another AXe command is using the simulator"), so a tap can't land mid-animation: check interrupting on a device. Taps by position (points, from the scenario's `ui.json`) skip the lookup that `--id` and `--label` do. After a tap, hit testing follows where things are going, so the next tap aims where the element ends up. Film what a render can show, and leave the rest to the device protocol.
- **A video of one frame** means the steps changed nothing: a lost tap (it has happened to the first motion line of a run) or an action that does nothing. `steps.txt` says where each tap landed; render it again.
- **Reading it, in a Linux session:** `ios/scripts/motion-strip.sh build/renders/light/<line>/motion.mp4`. It needs ffmpeg and python3 with Pillow, and writes beside the video, in `strip/`:
  - `frames/`: every frame at 60 fps, from 100 ms before the interaction to 400 ms after the strip.
  - `strip.png`: every 2nd frame for 600 ms (`SPAN`) after the interaction, each with its time, and a bar per frame of how much it changed from the one before.
  - `change.txt`: per frame, the time from the interaction, the mean absolute difference from the frame before (0–255) and a flag: `pop` (one frame carries far more change than its neighbours: a jump), `dead` (a still frame between moving ones: a dropped frame), `restart` (the screen stood still 50 ms or more, then moved again: two animations where one was meant).
  - The interaction is the first frame that changes after the first step in `motion.txt`; `AT=<seconds>` sets it (the second tap of a line, say). `CROP=w:h:x:y` (video pixels, 3× points on the render device) looks closer at one part, which also makes small changes count.
- **What it can't judge.** The simulator writes a frame only when the screen changes, runs well below the phone's 120 Hz, and often catches the first 50–100 ms of a change late, so judge the order and continuity of things (what rides with what, what overlaps, what jumps), not the exact curve, smoothness or frame rate; a `dead` frame on the runner is not a dropped frame on a phone. Haptics and Reduce Motion are checked on a device (`docs/device-protocol.md`).
