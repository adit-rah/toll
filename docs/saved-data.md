# Changing what's saved

For whoever changes a type that's kept in a file or in the Keychain. The files are on people's phones, written by versions that can't be changed any more, and there's no copy anywhere else.

`docs/architecture.md`, "Migration", is about the earlier app's `state.json`. This page is about everything on `SavedList` (`ios/Packages/SavedFiles`).

## Start with the test
Change the type and run `ios/scripts/test-rules.sh Start`. `KeptTests` holds every file against the newest sample of it and says which fields and choices came or went. Then:

| What changed | What to do |
|---|---|
| A new field that's optional or has a default when it's missing | Fill it in in `KeptTests/Filled+….swift`. Add a sample |
| A new case in a choice | Add a sample. A version from before reads it as a broken entry, so ask what losing that entry means there |
| A field or case is gone, renamed, or holds something else (minutes that were seconds) | The next `schema`, a step, and a sample |
| The same shape means something else | The same. No test can see this one |

The train adds the sample (`.github/scripts/train.sh`, with `ios/scripts/new-sample.sh`), so a branch doesn't commit one: what it changes in the samples of a file `main` knows is dropped. It replaces a sample that was never released and otherwise takes the next number. On a branch a missing sample is a warning; on a train it fails. CI fails if a sample that's in a `v*` tag was changed.

A sample is only worth something if the app wrote it. The code that saves a file writes its sample too, so its version is never filled in by hand. If a released sample turns out to be one no version wrote, it stays as it is: have that version's own code save a file, add it as `<number>.written.json`, and name the sample in `Sample.neverWritten` with the commit that proved it.

## A step
```swift
Format<Trip>(
  schema: 2,
  steps: [
    1: { old in
      var new = old
      new["minutes"] = (old["seconds"] as? Int).map { $0 / 60 }
      new["seconds"] = nil
      return new
    }
  ],
  new: Trip())
```
- A step works on the JSON as it was written and never on today's types, which will change again.
- It goes up by one. A file from three versions ago takes three steps.
- It takes any input. A value may be missing or be something else: leave it out and go on.
- It's quick, has no side effects, and never asks for the time.
- Never change a step that was released. Add the next one.

## What reading does
| The file | What the reader gets |
|---|---|
| Today's shape, whole | `.value`. It's read once, with no other work |
| Older | `.value`, moved in memory. Nothing is written yet |
| One thing in it is broken or can't be true | `.part(value, lost:)`: the value without the smallest entry around it, and the names of the fields something is gone from |
| Not JSON, or broken nearly everywhere | `.unreadable` |
| From a newer version | `.newer`. Nothing is written |
| The phone is locked, or this file stopped the app twice in a row | `.shut`. Nothing is written. Ask again later |

- **`.part` is a decision.** A broken field starts over as in `new`. Where that could look like an answer nobody gave, treat it as "can't tell": an answer about health is never "no" or "not asked" because its file was damaged.
- **`sense:`** takes out what can be read and can't be true, such as a night in 2090. A phone's clock can be wrong, so a date that's only in the future isn't proof.
- **Before anything is written** over an older or a broken file, the file as it was is copied beside it (`name.aside-1.json`). The first and the newest two stay, for 60 days, and never go in a backup.
- **A step that crashes** leaves its mark (`name.json.trying`). Two in a row and this version leaves the file alone.

## Work that can wait: a job
`Job` in `SavedFiles/Jobs` does one small piece each time it's asked. `Upkeep` runs the jobs, one at a time and once a day, away from the main thread, after the app has opened.

- Work out from the files what's left to do. Don't keep a place: the app can be killed between any two lines.
- A piece takes well under a tenth of a second.
- The app is right without the job. A page never waits for one.
- Nothing is deleted that wasn't kept aside or shown to have come over first.
- A job that stopped the app isn't run again by that version.
- Test it stopped at every step: `PretendDisk`'s `.stopsAt`, as in `JobsTests`.

To move files to today's shape there's nothing to write: give the store to `TodaysShape`.

## When it can't be saved
Every file is opened with the app's one `Filing` (`Trouble/Keeping/KeptFiles`), which a part is handed where it's made: `PartContext.files`, or `files:` on whatever opens the file. `OneDoorTests` fails for a file that goes around it. It does two things:

- **"Delete everything" shuts it.** Nothing that was on its way to the disk gets there, and it's open again only once the files are gone.
- **A page never waits for the disk.** What someone changes is kept in memory and written right after, in order, and several changes to one file become one (`Keeping/BehindFile.swift`). A file that hasn't been read whole is written the old way.
- **What's asked of the lock is written first**, in `asked.json`, before setup's answers and the plan that go with it. If the app is closed in between, the next opening asks the lock again, and says when it was tapped: the lock knows what no longer counts by then. `tries` counts the openings that ended while the lock was at that very one, and after two it isn't asked again. `no` is why the lock didn't do it, or that it was given up on, and stays until a page has said so. All are in the order they were tapped, the oldest first. While the file can't be read, or a newer version of the app wrote it, nothing is written over it. It's gone once everything in it is done or said. `openedBy` is the version of the app that someone had last opened: when another was opened since, such as an older one that knows nothing of the file, what they chose there is newer and nothing in the file is asked again. When it can't be saved, whichever page is open says that the last change isn't saved yet.
- **What iPhone last said the app may do** is in `phone-said.json`, for the first page of the next opening, which waits for no answer. iPhone is asked again at once, and what it says then counts.
- **What a full or locked iPhone refuses waits.** The change is kept in memory and in a file beside its own (`waiting-….json`), and tried again with the next save, on coming back and when the iPhone is unlocked. Whoever writes still hears that it isn't on the disk.

| The file | What's kept | Where it's said |
|---|---|---|
| Any, unless its row says otherwise. Only the app's own pages write it | The whole file. It's put back only if the file is as it was, so nothing deleted or newer is written over | Nowhere: its `waiting-` row comes by itself |
| Something else writes it too: `messages.json` | The change, field by field, on top of what's there by then | `open(…, join: .changes(…))` |
| It's made again at every opening, or someone is told "no" at once, as with `friends.json` | Nothing | `ifUnsaved: .isLeft("why")` on its row |
| The lock's | Never: they're the lock's own, and nothing stands between it and its disk | |

### How a keeper opens its file
`PartContext.files`, or `phone.files` where the app's parts are made, is the way to every file. `disk:` is for tests only, and `PartContext` has none to hand on.

| What opens it | How |
|---|---|
| A keeper of answers | `AnswersFile(.choices, kept: $0, files: context.files)`. `SavedKeeper` does it by itself |
| A keeper made on what another keeps | `NightChoices(kept: context.kept, files: context.files)` |
| A keeper with a store of its own | `context.files.open(.view, in: folder, format: Format())` where it had a `SavedStore`. It's `any Storing<Value>`, which reads, writes, changes and deletes as a store does |
| A file something else writes too | `KeptFiles.open(…, join:)`, once in each start |
| Friends | `FriendsDesk.onPhone(kept:files:letters:)` |
| Something that takes only a disk, such as a widget's file | `disk: files.disk`. Nothing waits there, so its row says `ifUnsaved: .isLeft("why")` |

Its rows go in `SavedList+<Part>.swift` and what writes them in `Writers+<Part>.swift` (`ios/scripts/write-found.sh`).

**It can be shut when the keeper is made:** iPhone started the app while the phone was locked, or the last opening was cut off while deleting and what's there is about to go. A shut file reads as `.shut`, which `AnswersFile` gives as `.unread`. So a keeper says it has read its file only after `.none` or `.kept`, not after writing it either, asks again at the next reading, and on `forget()` drops all it holds and calls nobody back.

**What's written over a file nobody could open goes on top of it later.** `KeptStore` keeps what was said, and once the file opens it joins the two field by field (`SavedStore.adding`): a field that was given something takes its place, and new entries come beside those in a list or a table. It does the same for a keeper that goes on writing without having looked. It takes what an empty value has for "nothing was said", so a type that's kept should be readable from an empty file (`new` in its `Format`, or its own `init(from:)`). Three things it can't do, so the keeper does:

- Something taken away can't be told from something never said. Keep the command, and carry it out once the file has been read, as `SavedKeeper` does.
- `keepOnly` answers false and leaves the file alone. Ask again.
- A file whose row is `.isLeft` takes nothing, and says `.notNow`.

`LockedStartTests` and `LaunchAfterDeletionTests` open the app with every part in `Parts/` over files from before.

## Not from here
- **The lock's files** (`kept/lock*`). The lock reads, mends and clears its own. No job touches them. Only "Delete everything" does.
- **Notes between friends.** Phones with different versions read each other's, so a new field is always optional, and an old one never changes its meaning.
- **Names are formats too:** files, Keychain items, timers and notifications. A renamed one is a new one, and the old one has to be cleared.
