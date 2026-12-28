# Working on the Mac

For an agent running on a founder's Mac (Claude Code in a terminal, or a cloud session attached to the Mac through Remote Control). Everything a cloud session does through `render.yml` runs here directly: the first build takes a couple of minutes, after that a change builds in seconds and a screen renders in about ten. Do not push `[render]` commits from here; render locally.

## Once
1. Xcode 26.5 or later (App Store), opened once to install the iOS simulator runtime.
2. `brew install cameroncooke/axe/axe` (accessibility trees, taps).
3. Optional, for driving the simulator from Claude without scripts:
   - MobileBuildMCP: `claude mcp add MobileBuildMCP -- npx -y mobilebuildmcp@latest mcp`.
   - Xcode's own MCP server: in Xcode, Settings → Intelligence → turn on the MCP server, then `claude mcp add --transport stdio xcode -- xcrun mcpbridge`.

## The fast loop
```sh
SCENARIOS=empty ios/scripts/render.sh   # build (incremental) and render one screen
```
Then read `build/renders/light/empty/screen.png`, `ui.json` and `log.txt`. Scenarios, steps, variants (`VARIANTS="light ax5 dark"`) and output are the same as the cloud renders; see `docs/renders.md`. `BUILD_ONLY=1 ios/scripts/render.sh` is the fastest compile check there is.

## By hand
Any Debug build opens a scenario when launched with `-TollDemo <scenario>`: `xcrun simctl launch booted com.advan.toll -TollDemo <scenario>`. In Xcode: Edit Scheme → Run → Arguments.

## Tests
`swift test --package-path ios/Packages/Lock`, and the same for any other package

## What still needs the phone
Shields, the picker, DeviceActivity, region monitoring and Screen Time authorization do not work in the simulator. Install from Xcode on a device with the Family Controls (Development) entitlement and run `docs/device-protocol.md`.

## Asking the Mac
From anywhere with git, without a run on GitHub:
```sh
ios/scripts/ask-mac.sh compile <branch> --wait
ios/scripts/ask-mac.sh test <branch> Lock --filter "ClockTests" --wait
ios/scripts/ask-mac.sh render <branch> --scenarios "new-list" --variants "light ax5" --wait
```
It adds a file to the branch `mac/jobs`. The answer is the one commit of `renders/mac/<branch>` (as `docs/renders.md` describes) or `renders/mac-compile/<branch>` (passed or failed, the errors, the end of the log), or `renders/mac-test/<package>/<branch>` (passed or failed, and what failed); with `--wait` it's put into `build/mac/`. Compiles come first, then tests, then pictures, the oldest of each first (but after a test, a picture job's app is built before the next one), and a newer job of the same kind for the same branch (and package) replaces one still waiting. A test is `swift test` on macOS for one package under `ios/Packages`, for 7 minutes at most; a filter is one or more names with spaces between them, and one that matches no test counts as failed. The pictures are of iOS 27.2, so compare them only with others from the Mac. If the Mac isn't there, the script says so and ends with 2.

## Being the Mac
`ios/scripts/mac-jobs/mac-jobs start | stop [--now] | pause | resume | status | log`, with `MAC_JOBS` set to the folder it may write in: a clone in `repo`, AXe 2.2.0 in `tools/axe-2.2.0`. It starts nothing on battery, with under 25 GB free, when it's hot or when memory is short, and keeps its folder under 30 GB. Tests: `python3 ios/scripts/mac-jobs/test_mac_jobs.py`.

### What a job can reach
A job runs a commit of this repo's own branches, under `job.sb`: no network, no keys, a clean environment, and no writing outside its folders. Outside the program's folder, these are still written:
- `~/Library/Developer/CoreSimulator`: the simulators `dusk-1`, `dusk-2` and so on, which AXe can't find anywhere else, and `~/Library/Logs/CoreSimulator`.
- In those simulators, the folder of the app being drawn, which `render.sh` uses to name the next scene.
- The temporary and cache folders macOS gives each person (`/var/folders/…/T`, and `C/com.apple.DeveloperTools`), except what apps keep there, and `/var/tmp/sh-thd*`.
- `~/Library/Logs/DiagnosticReports`, if the app crashes.

**The simulator isn't inside that wall.** Its service belongs to macOS, runs what a job asks it to, and an app in a simulator can write wherever the person can. So the wall stops accidents, not a commit written to get out: only those who can push here can ask. Test jobs get no simulator, and can't have macOS open a program for them either.
