# ios

`Toll.xcodeproj` has five targets. All but the widgets need the Family Controls entitlement:

| Target | Folder | Role |
|---|---|---|
| `Toll` | `App/` | The app. Thin: shows `RootView` from `AppRootOnPhone` (package `AppRoot`). |
| `TollShieldConfig` | `ShieldConfig/` | The locked app's page. Writes nothing to the App Group, returns in milliseconds. |
| `TollShieldAction` | `ShieldAction/` | The locked app's buttons. Each looks at the lock first. The main one closes; the second, and every line of its menu but "It's urgent", go on in the app (iOS 26.5+). |
| `TollWidgets` | `Widgets/` | The widgets and controls. No Screen Time permission. |
| `TollMonitor` | `Monitor/` | DeviceActivity callbacks: the lock's timers. Under 6 MB: the lock and nothing else. |

The minimum is iOS 26.5, where the locked app's page can open the app directly (decisions D2). Logic lives in `Packages/`, one package for each part (`docs/architecture.md`). Some have a README. Targets use synchronized folders: add a file to the folder, never to `project.pbxproj`.

## Configuration
`Config/Base.xcconfig` holds the bundle id, App Group and team id. The bundle ids are Toll's: their Family Controls approvals carry over. To sign with a different team locally, put `DEVELOPMENT_TEAM = <team id>` in `Config/Signing.xcconfig` (git-ignored).

## Xcode Cloud
It builds tags: `v*`, made by the `release` workflow, for TestFlight, and `store-v*`, made by a person, for the store (`docs/releasing.md`). The tag sets the version: `ci_scripts/ci_post_clone.sh` turns `v0.2.0` into version 0.2.0 with Xcode Cloud's run number as the build.

## Not testable here
Shields, DeviceActivity, region monitoring and authorization only run on a device: `docs/device-protocol.md`.

## Seeing screens without a Mac
Debug builds open straight into a screen state with `-TollDemo <scenario>`; `scripts/render.sh` screenshots each one on a simulator and `render.yml` runs it on GitHub. See `docs/renders.md`; on a Mac, `docs/local-mac.md`.
