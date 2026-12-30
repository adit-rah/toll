# Controls, movement and the stage

How each control behaves, its times and when it's done: [`../controls.md`](../controls.md). These are the ways it has gone wrong.

- **A switch or tick flickers, or its row jumps, though before and after look right.** It's drawn from the page's data, so what the tap forgets or doesn't predict shows until the answer comes. Keep the row's value and place while it turns, and test the page in between ([tests.md](tests.md)).
- **A fault in one control gets mended on one page.** Every control lives in `ios/Packages/Stage`, once. Mend it there, and the rules that aren't SwiftUI in `StageRules`, where Linux tests them (`Stage/Tests/StageRulesTests`).
- **"The button does nothing" gets guessed at.** The stage tells its host about each tap it ignores (`.ignored` in `Stage/Sources/Stage/StageActions.swift`), and "What happened" notes it. Count those first.
- **A row and a button on one page share an id,** and one is taken for the other. Tell them apart by kind as well (`SweepItems.swift` in `Start/Tests/StartTests`).
- **A hold covers a button, or does nothing until the finger lifts.** Use iPhone's own (`onLongPressGesture`): it answers at half a second and lets go of a finger that strays 10 points. Stop its area above the buttons (`holding` in `Stage/Sources/Stage/StageView.swift`).
- **A slow step of an earlier tap pulls someone back to a page they left.** A step that only shows something is dropped once the page has turned (`Walk.carryOut` in `StageRules/Walk.swift`). Keep that for any new kind of step.
- **Two things turn the page in one tap and only the last is seen,** because each starts from the page on show. Pages that follow each other are one turn, and the lock's movement goes with the page's (`Walk.parts`, `MoveCause.isTheLock`).
- **What's at the bottom of a page is never seen at the largest text,** and the page looks finished. Check that anything added low on a page is reachable, or that the page shows it goes on.
- **A tick, name or mark is left behind when its control moves,** because it's a view of its own, put in with `if on { … }`. Keep it in the piece it belongs to, always there, and fade it; `geometryGroup()` keeps a row together.
- **A page leaves by the movement it came by.** SwiftUI gives a view that's already there no transition of another kind: only other values of the same one. `Motion.transition` (`Stage/Sources/Stage/Transitions.swift`) is always the same kind, so keep any new movement a value in it.
- **An outline vanishes when a second movement starts before its first has ended,** because its width was animated. Draw both outlines and fade the one that says it's chosen (`outlined`, `shows` in `Stage/Sources/Stage/Marks.swift`).
- **Two things change in the same tap and are drawn frames apart,** because one is a view's own state and the other comes from the page. Work the one out from the other, so it can't matter which comes first (`StageRules/Lifted.swift`).
- **A tap is lost, or half of a new page is drawn, because what's drawn is worked out from several values.** One value is drawn (`StageRules/Shown.swift`), and only `draw` and `move` in the stage change it. Where someone is (`Journey`) changes first and at once.
- **A row stays lifted, or the light stays pulled down, after a call comes in.** SwiftUI doesn't call `onEnded` for a finger iPhone took away. A `@GestureState` goes back by itself, so let go when that does.
- **The page someone went back to stays old,** because what they had just tapped was only done after it was drawn, and an answer to a page that's gone was skipped. `Walk.carryOut` says when something was done since the last page it drew, and the stage reads the page on show again.
