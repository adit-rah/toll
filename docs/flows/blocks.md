# Blocks and the block editor

**What it's for:** every block in one place. The night leads as its own card; other blocks (Study, Work, Gym, Other) are compact rows, and adding one is a kind, the apps and Save. Editing changes the name, kind, apps, hours and place in place. A change to a block that is on waits until it ends. Every block has its own pauses, set in a Pauses section under its details (D136): the night only its count a week, None among them; another block its count, the wait first and how long a pause opens it. Another block has a switch under its details: it can't be turned off inside its hours, and turned on inside them it first locks at its next start. The night's editor is "Your nights": no name, no kind, no Delete, and its place is home, set with the same map as Tonight and Settings.

**Implements:** D29 (blocks), D39, D40 and D45 (the limits: 40 apps and sites, 8 sets of hours, 8 blocks), D63 and D64 (the tab, the limits pinned at the bottom), D68 and D73 (quieter blocks, adding in three taps, kinds bring names and hours), D37 and #63 (a place without Always: run anyway or wait), D84 (the night's Place opens the home map), #110 (lines as glyphed facts, apps as icons, the folded group), D87 (the note for a block that's on sits above Save and never moves the page), B-3 (edits to an active block wait), #161 (the switch: never off inside its hours, on from the next start, none for the night; B-4), D136 (each block's own pauses; none in onboarding), D142 (a note when some apps are also on a block with overlapping hours).

**Code:** `TollFeatures/Blocks/` (`BlocksView`, `OtherBlocks`, `AppsRow`, `BlockEditorView`, `BlockEditorModel`, `BlockEditorParts`, `PausesCard`, `HoursInline`, `BlockAppsView`, `PlacePicker`); `TollCore/Domain/Pauses.swift` (`Block.Pauses`, `fitted`); `TollCore/App/BlockOverlap.swift`, `BlocksSnapshot.swift`, `BlockRows.swift`, `BlockFacts.swift`, `BlockGroup.swift`, `BlockDraft.swift`, `BlockLimits.swift`, `BlockSwitch.swift`; `Engine.apply(.saveBlock, .deleteBlock, .savePlace)`, `Engine.validate`.

```mermaid
flowchart TD
  tab["Blocks: the night's card, other blocks as rows, New block, the limits pinned as two bars (apps and sites, sets of hours)<br/>render: blocks, blocks-day"]
  tonightStrip["Tonight: a strip segment's Edit, or Set your night<br/>render: home-strip-day"]
  tab -->|"the night's card"| nightEditor
  tab --> many{"More than 3 other blocks?"}
  many -->|"no"| rows(["Each its own row"])
  many -->|"yes"| folded["One row: 4 other blocks, the kinds' glyphs, or the one on now with its lock<br/>render: blocks-many"]
  folded -->|"a tap, or one on now"| unfolded["The rows open under it; a tap folds them<br/>render: blocks-many-day"]
  rows -->|"a block's row"| editor
  rows -.->|"a block switched off"| offRow(["Its row: a dashed tile, the title in grey, the power glyph and Off<br/>render: blocks-off"])
  unfolded -->|"a block's row"| editor
  tonightStrip -->|"Edit"| editor
  tab --> canAdd{"Fewer than 8 blocks and a set of hours free?"}
  canAdd -->|"no"| full(["New block greyed: Up to 8 blocks, or the hours are full and what frees a set"])
  canAdd -->|"yes: New block"| kinds["New block: Study, Work, Gym, Other<br/>render: block-new"]
  kinds -->|"picks a kind"| kindApplied[("draft: the kind's name and hours,<br/>e.g. Gym 6–7 pm weekdays")]
  kindApplied --> firstPicker{{"Apple's apps picker, at once"}}
  firstPicker -.->|"picked, or closed"| newDraft["The new block: name, Apps, hours, Place (Anywhere)<br/>render: block-new-gym"]
  newDraft --> editing

  editor["Edit a block: kind, name, Apps, hours, Place, Pauses, Delete block, Save<br/>render: block-edit"]
  editor --> isOn{"The block on now?"}
  isOn -->|"yes"| onNote["Study is on until 5:00 pm. above Save for after 5:00 pm<br/>render: block-edit-on"]
  isOn -->|"no"| editing
  onNote --> editing

  editing(["Editing"]) -->|"kind chip"| kindFollow[("draft: name and hours follow the kind only while still the old kind's defaults")]
  editing -->|"Apps, with none yet"| picker{{"Apple's apps picker"}}
  editing -->|"Apps, with some"| appsList["The apps, the count against the limit, Choose more, Done<br/>render: block-night-apps"]
  appsList -->|"Choose more"| picker
  appsList --> hasCategory{"A whole category chosen?"}
  hasCategory -->|"yes"| keptOpen["Always open (D140): the line to keep one app of a category open, iOS's rows of the kept apps, 2 of 10, Choose apps to keep open<br/>render: block-night-apps"]
  hasCategory -->|"no"| noKept(["No Always open; any kept apps go on Save"])
  keptOpen -->|"Choose apps to keep open"| keptPicker{{"Apple's apps picker, a second one"}}
  keptPicker -.->|"closes"| keptOpen
  keptOpen -->|"more than 10"| keptOver(["11 of 10 in amber, a note to remove some; Done and Save stay off"])
  editing -->|"From, Until, the day chips"| hours{"A ninth set of hours?"}
  hours -->|"yes"| hoursFull(["Said under the hours; Save stays off"])
  hours -->|"no"| editing
  hours -.->|"either way"| length(["The length under the fields: 8 h, or the night's sleep and the minutes locked around it"])
  editing -->|"the switch (not the night)"| switchCheck{"Inside its hours?"}
  switchCheck -->|"yes, and on"| switchLocked(["The switch dimmed: Can be turned off after 5:00 pm<br/>render: block-edit-on"])
  switchCheck -->|"yes, and off: turned on"| switchWaits(["Starts at its next hours, Wed 9:00 am<br/>render: block-edit-off: tap --label On"])
  switchCheck -->|"no"| switchFree(["On or off; off says nothing locks on its hours<br/>render: block-edit-off"])
  switchWaits --> editing
  switchFree --> editing
  editing -->|"Pauses: a week, Wait first, Opens for (steppers)"| pauses(["0 reads None: the wait and length go, and the note says its block screen offers none; Monday noon brings them back<br/>render: block-edit: gesture scroll-down"])
  pauses --> editing
  editing -.->|"apps, hours or the switch change"| sharedCheck{"On, and some of its apps also on another block that's on in some of the same hours? (BlockOverlap, Blocklist.shared)"}
  sharedCheck -->|"yes"| sharedNote(["Under the notes, fading in place: 2 of the apps you chose are also on your night. A pause can't open them while both are on. (whole categories said apart: 2 apps and 1 category you chose …)<br/>render: block-edit-shared"])
  sharedCheck -->|"no"| editing
  sharedNote --> editing
  editing -->|"Place"| placePicker["Place: search, current location, or Anywhere; then the map and its size<br/>render: block-place"]
  placePicker -->|"Use this place, or Use anywhere"| editing
  editing -->|"Save block / Save"| canSave{"A kind, some apps, valid hours, within 40 apps and sites,<br/>a name of 1–24 characters?"}
  canSave -->|"no"| editing
  canSave -->|"yes"| alwaysCheck{"A place, and location short of Always?"}
  alwaysCheck -->|"yes"| withoutAlways["Without Always: Only at Library, or Run anyway<br/>render: none"]
  withoutAlways -->|"Only at …: waits for Always"| save
  withoutAlways -->|"Run anyway"| save
  alwaysCheck -->|"no"| save
  save{"The engine: too many blocks, places, sets of hours, apps, or apps kept open?"}
  save -->|"refused"| refusal(["A note says why; nothing saved"])
  save -->|"turned off inside its hours"| refusal
  save -->|"turned on inside its hours"| onNext[("state.json: on, and the hours it's in count as ended (B-4); it first locks at the next start")]
  onNext --> popped
  save -->|"block on now"| held[("state.json: pending edit; applied when it ends (B-3); its row says so in amber with a clock")]
  save -->|"otherwise"| applied[("state.json: the block, its pauses fitted to the config's choices (the night's wait and length the config's); schedules and shield on the next reconcile")]
  held --> popped(["Back to where it came from: Blocks, or Tonight's strip"])
  applied --> popped

  editor -->|"Delete block"| deleteSheet["The delete sheet: what stops being locked; the other blocks stay<br/>render: block-delete"]
  deleteSheet -->|"Delete block, or Delete at 5:00 pm while on"| deleted[("state.json: removed now, or pending delete; its place, if no other block uses it,<br/>forgotten then or at the end, and no longer watched (D130)")]
  deleteSheet -->|"Cancel"| editor
  deleted --> popped

  nightEditor["Your nights: Apps, the hours (weeknights and Fri and Sat nights if they differ; the chips are the evenings the nights begin on, a bed after midnight included, D151), Place, Pauses a week (None to 7)<br/>render: block-night"]
  nightEditor -->|"Place"| homeSheet["The home map sheet, see set-home.md<br/>render: set-home-set"]
  homeSheet -.->|"closes: the editor reads home back"| nightEditor
  nightEditor -->|"Apps, hours, pauses a week"| editing

  classDef system stroke-dasharray: 5 3
  class firstPicker,picker,keptPicker system
```

The tab bar hides on the editor so Save can sit at the bottom. At accessibility sizes, and at xxxL on a phone under 700 pt tall (the SE), only Save is pinned (#178); Delete block and the note for a block that's on end the scrolling page, the note last, so its coming moves nothing (#162; `render: ax5/block-edit-on`). Saving a place moves it for every block that uses it (`savePlace` keeps its id); a move of a place an active block uses waits like an edit. A place another block lets go of, by Delete or by a new place or Anywhere, is forgotten once no block uses it, stored or held, so it stops being watched and counting toward the 20; Home stays after "Use anywhere" (D130).

**Always open** (D140) keeps apps open inside the block's categories: its store's categories leave them out (`.specific(categories, except:)`), in that store only, so another block that locks the same app or category still locks it. They're counted apart from the 40, at most 10 a block. Times on Blocks read "9:00 am – 5:00 pm", as everywhere but a chart's axis (D140).

## Doubts
- **A kept app can't be checked against its category:** the picker lets any app be chosen, and Dusk can't see which category an app is in. One outside the block's categories changes nothing, since it isn't locked anyway.
- **The switch waits for Save,** like every other change in the editor; a block switched off or on has no other place to say so than its row on Blocks.
- **Off is refused inside the hours even away from the block's place,** when nothing is locking: otherwise leaving the place, switching off and coming back would be a way out.
- **The folded group forgets a tap** when Blocks leaves memory: it follows whether a block is on again.
- **No render reaches the apps list or the Without Always question.** The simulator has no app tokens, so the apps list is empty there anyway.
- **The note on shared apps (D142) compares names only** (decoded once when the editor opens; a kept-open app is never counted, since a block keeps open only apps it doesn't name): an app named in this block and locked by its category in another isn't counted, since Dusk can't see which category an app is in. Hours are compared as each block would be saved, the night's with its minutes before and after sleep; places aren't, so two blocks at different places that can't both be on still get the note.
- **The night can't be left without apps:** removing every app in the picker keeps Save off (`canSave`), with no note saying why beyond the Apps row's "Choose apps to save".
