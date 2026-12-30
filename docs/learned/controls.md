# Controls, movement and the stage

How each control behaves, its times and when it's done: [`../controls.md`](../controls.md). These are the ways it has gone wrong.

- **A switch or tick flickers, or its row jumps, though before and after look right.** It's drawn from the page's data, so what the tap forgets or doesn't predict shows until the answer comes. Keep the row's value and place while it turns, and test the page in between ([tests.md](tests.md)).
- **A fault in one control gets mended on one page.** Every control lives in `ios/Packages/Stage`, once. Mend it there, and the rules that aren't SwiftUI in `StageRules`, where Linux tests them (`Stage/Tests/StageRulesTests`).
- **"The button does nothing" gets guessed at.** The stage tells its host about each tap it ignores (`.ignored` in `Stage/Sources/Stage/StageActions.swift`), and "What happened" notes it. Count those first.
- **A hold fires on a slow swipe, or its area covers a button.** Give a hold a movement limit (10 points), open on lifting, and stop its area above the buttons (`StageRules/HeldPicture.swift`, `HeldPictureTests`).
- **A slow step of an earlier tap pulls someone back to a page they left.** A step that only shows something is dropped once the page has turned (`onlyShows` in `StageActions.swift`). Keep that for any new kind of step.
- **What's at the bottom of a page is never seen at the largest text,** and the page looks finished. Check that anything added low on a page is reachable, or that the page shows it goes on.
- **A tick, name or mark is left behind when its control moves,** because it's a view of its own, put in with `if on { … }`. Keep it in the piece it belongs to, always there, and fade it; `geometryGroup()` keeps a row together.
