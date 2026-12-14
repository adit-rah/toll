# Only when I'm home

**What it's for:** letting the night wait until the phone is home, when it wasn't set in setup (D153: setup's "This is home?" step is in [onboarding.md](onboarding.md)). Here, While Using is asked from the map's button, then Always once. Short of Always and Precise, home is still saved and the night keeps its set times wherever the phone is. Once home is set, the same sheet offers the way back, "Use anywhere", and a size for home's circle.

**Implements:** D68 and D71 (offered after the first night, saved once at the end), D153 (home's size: Small, Medium, Large, 100, 150 and 300 m from `TollConfig.home.radiusChoices`, 150 the default; setup's step; Always from Tonight's note), D84 (one home picker from Tonight, Settings and the night's editor; "Use anywhere"), D8, D10 and D37 (without Always and Precise, the night runs on its hours), B-3 (a change during the night waits until it ends).

**Code:** `TollFeatures/Setup/SetHomeFlow.swift`, `SetHomeModel.swift`, `HomeMapView.swift`, `HomeMap.swift` (the map, its row and the sizes, shared with setup's step), `PermissionsView.swift` (`LocationView`, `AlwaysView`, `LocationOffView`); `Engine+Home.swift` (`setHome`, `useAnywhere`); `TonightCard.home`; `AppModel.readPermissions` and `locationMode`.

```mermaid
flowchart TD
  card["Tonight: Only when I'm home? card<br/>render: home-card"]
  settingsRow["Settings: Only when I'm home row<br/>render: settings-anywhere"]
  nightEditor["Your nights editor: Place row<br/>render: block-night"]
  card -->|"Not now: final"| dismissed[("state.json: dismissedCards gets home; the card never returns")]
  dismissed --> notNowNote["In the card's place: gear · You can find it in Settings later.<br/>fades on its own (D137, tonight.md)<br/>render: home-not-now"]
  card -->|"Set home"| sheetOpen
  settingsRow -->|"tap"| sheetOpen
  nightEditor -->|"tap Place"| sheetOpen
  sheetOpen(["The sheet opens on the map"]) --> homeSet{"Home already set<br/>(a held edit counts)?"}
  homeSet -->|"yes: the map opens on it"| mapSet["Where do you sleep? with Use anywhere<br/>render: set-home-set"]
  homeSet -->|"no"| locNow{"Location permission now?"}

  locNow -->|"not asked"| askFirst["The map without a circle, the privacy line, Find my location (D133)<br/>render: set-home-ask"]
  askFirst -->|"Find my location"| whileUsingPrompt{{"iOS: While Using prompt, over the map"}}
  whileUsingPrompt -.->|"answered"| locNow
  locNow -->|"While Using or Always"| finding["Where do you sleep? Finding where you are…<br/>render: set-home"]
  locNow -->|"off or approximate"| mapOff["Map without a circle: Open Settings, Not now<br/>render: set-home-off"]
  mapOff -->|"Open Settings"| iosSettings{{"iOS Settings: Dusk › Location"}}
  mapOff -->|"Not now"| cancelled(["Sheet closes; nothing saved"])
  finding -.->|"a fix"| map["The map with home drawn as a circle; Small · Medium · Large, the row saying what it covers<br/>render: set-home"]
  finding -.->|"no exact fix"| noFix["No exact location yet: Try again<br/>render: none"]
  noFix -->|"Try again"| finding
  map -->|"Move, drag, Done; or a size"| map
  map -->|"Cancel"| cancelled
  mapSet -->|"Cancel"| cancelled

  map -->|"This is home"| hasAlways{"Always already?"}
  mapSet -->|"This is home"| hasAlways
  hasAlways -->|"yes"| saveHome
  hasAlways -->|"no"| allowLoc["Allow location<br/>render: set-home-location"]
  allowLoc -->|"Allow, While Using not asked"| whileUsingPrompt2{{"iOS: While Using prompt"}}
  allowLoc -->|"Allow, While Using, Always not asked yet"| alwaysPrompt{{"iOS: Change to Always Allow prompt<br/>(asked once: UserDefaults askedAlways)"}}
  whileUsingPrompt2 -.-> allowLoc
  alwaysPrompt -.-> allowLoc
  allowLoc -->|"Continue, once settled"| afterLoc{"Location now?"}
  afterLoc -->|"Always"| saveHome
  afterLoc -->|"While Using"| chooseAlways["Choose Always<br/>render: set-home-always"]
  afterLoc -->|"approximate, off or not asked"| locOff["Your night keeps its set times<br/>render: set-home-location-off"]
  chooseAlways -->|"Open Settings"| iosSettings2{{"iOS Settings: Dusk › Location"}}
  iosSettings2 --> saveHome
  chooseAlways -->|"Not now. Use the set times."| saveHome
  locOff -->|"Change in Settings"| iosSettings2
  locOff -->|"Continue"| saveHome

  saveHome[("Command.setHome: Home place and the night's place<br/>state.json; held until the night ends if it is on (B-3)")]
  saveHome --> mode{"Always and Precise?"}
  mode -->|"yes"| watch[("CLMonitor 'places' watches Home<br/>opened only once Dusk has Always, never before (D98)")]
  watch --> homeNight["Tonight: At home · apps open at …, Once you're home · apps open at … before the night,<br/>or Night ends at … while away in it (D140)<br/>render: home-evening, home-away"]
  mode -->|"no"| locNote["Tonight: the location note: Choose Always while iOS hasn't asked and nothing is locked (D153), else Change in Settings<br/>render: home-location"]
  locNote -->|"Choose Always"| alwaysPrompt2{{"iOS: Change to Always Allow prompt (once)"}}

  mapSet -->|"Use anywhere"| anywhere[("Command.useAnywhere: the night's place cleared; Home kept<br/>held until the night ends if it is on")]
  mapOff -->|"Use anywhere, when home is set"| anywhere
  anywhere --> anywhereNight["Tonight: Anywhere · apps open at …<br/>render: home-anywhere"]

  classDef system stroke-dasharray: 5 3
  class whileUsingPrompt,whileUsingPrompt2,alwaysPrompt,alwaysPrompt2,iosSettings,iosSettings2 system
```

The night's editor reads the saved place back when the sheet closes (`BlockEditorModel.homeChanged`), so its own Save doesn't undo the sheet's change. Settings' row reads "On from 7:00 am" or "Off from 7:00 am" while a change is held (`DuskState.homeChangeAt`).

## When the card shows
The home card is one of Tonight's offers ([tonight.md](tonight.md), Tonight's band): no problem showing, the free nights not over, nothing blocking, not in the hour before the lock, a night ended since setup, no gap card or flow due, home not set and the card not put away. Last night's row may sit under it in the morning.

Under the map's privacy line, once location is on: "Arriving home can take a few minutes to register." iOS notices an arrival within 3 to 5 minutes on average (decisions §5), so the night can start a little after the person is in (D140).

**Home's size** (D153): Small (100 m, "This building"), Medium (150 m, the default, "This building and the street around it") and Large (300 m, "A few streets around it"), as chips under the row, stacked at accessibility sizes; the chosen one is filled, ticked and read as selected. The circle and the map's zoom follow at once. The fix that places home is the first within a third of the smallest size (33 m), or after 8 s without one, within a third of the default (50 m), still well inside a Small circle (`TollConfig.Home.fixAccuracy`); a size changes only the circle. A home saved at a size the map doesn't offer (before D153) has no chip chosen, and the row says "Home and the area around it". The region `PlaceMonitor` watches is the saved place's radius, so a new size takes effect when it's saved, held until the night ends if it's on (B-3).

## Doubts
- **"Open Settings" on Choose Always saves home at once** and closes the sheet while the person is still in iOS Settings (`AlwaysView` calls `openSystemSettings()` then `finish()`). Intended (#141): home is saved short of Always anyway (D37), so nothing waits on the Settings visit, and Dusk never asks again about it; coming back, Tonight's location note says whether Always was given, or is gone because it was.
- **The map's button keeps its line** (#135): the bar always has a link's room, empty where there's no link (`LinkRoom`), so "This is home" and "Open Settings" with "Not now" sit at the same height (`set-home`, `set-home-off`).
- **No render shows the map without a fix** ("No exact location yet") or the Allow screen after While Using was given.
- **"Not now" on the blocked map** shows only when home isn't set; with home set, the blocked map offers "Use anywhere" instead, so the only way out without changing anything is the toolbar's Cancel.
