# Saved files

How a file changes shape, how it's opened and what happens when it can't be saved: [`../saved-data.md`](../saved-data.md). Beyond that:

- **Read, then write, in two steps brings back what was deleted in between.** Use `change` on the store: one step.
- **Work begun behind a page goes round the door that a deletion waits at,** and writes beside it. Take the same door as the page's own (`DooredLock` in `Start/Sources/Start`).
- **A field is written and never read back,** and no screen shows it. Fill it in under `Start/Tests/KeptTests` and check that it comes back after a restart.
- **Work that lives only in a view's task is lost when the app closes,** leaving half a choice. Write down what was tapped before carrying it out (`asked.json`; `Start/Tests/StartTests/Life/ClosedInBetweenTests.swift`).
- **After an update or a step back to an older version, an old waiting choice goes over a newer one.** Anything replayed at opening says which version and when (`openedBy` in `saved-data.md`).
- **A second "Delete everything" beside a slow first one erases what was just set up.** One deletion runs at a time (`Start/Tests/StartTests/OneDeletionTests.swift`); test a new saved file against a deletion cut off at each step.
- **A branch commits a sample of a saved file.** Don't: the train writes them (`ios/scripts/new-sample.sh`). On a branch a missing sample is only a warning, so say in your report which file changed shape.
