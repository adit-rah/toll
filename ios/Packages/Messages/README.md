# Messages

Decides the one thing the app says at a moment, and is the only part that can interrupt someone.
Saying nothing is often right.

| Target | What's in it |
| --- | --- |
| `Messages` | Recipes, the queue, the card picker, limits, the notification and alarm plans. No Apple frameworks: the time, the calendar and the history are handed in. |
| `SafetyCheck` | Removes a message, or swaps in a fixed one, for someone's situation. The only code that can approve one. |
| `MessagesDevice` | iPhone's notifications and alarm. No rules. |

## Adding a message

Write one `Recipe` in a new file in `Sources/Messages/Recipes`, and put it in `Recipe.all`.

```swift
extension Recipe {
  static let goOutsideExample = Recipe(
    "go-outside-example",             // limits and "not again" are kept by this
    [.line],                          // line, card, question, notification or friend
    rank: .waking,                    // who wins when two are true
    about: [.reminder],               // all the safety check reads, so say everything it is
    off: .planLines,                  // the switch in Settings that stops it
    needs: [.planLine(.goOutside)],   // apps unlocked, a lock ahead, a plan line, a fact, a permission
    shows: { context in               // when it's true, and nil when it has nothing to say
      context.during(context.wake, context.moment(.goOutside)?.at)
    },
    words: { context in               // the sentences come from Words.swift
      (context.words.goOutsideWhenLight, nil)
    })                                // up to two buttons, each an AppCommand
}
```

- Words go in `Words.swift`, with times filled in and always with am or pm.
- A number that could be tuned goes in `Numbers.swift`, named.
- A line must still be true if it's drawn an hour late: give a time, never "in 20 minutes".
- A question's place in the queue is its place in `Recipe.all`.
- A fact nobody fills yet is declared in `Facts.swift`; a message that needs it stays quiet.
- A new topic of concern is a case in `Promises` and a row in `SafetyCheck`.

## Checks

`EveryRecipeTests` runs on everything in `Recipe.all`: a recipe fails if it never fires there, so add
whatever world it needs. It checks the wording (`Tests/MessagesTests/WordingRules.swift` is the one
place a fuller wording check goes), truth an hour late, the off switch, nothing at night and what the
safety check removes. `SimulationTests` runs 1,000 made-up people for 60 days; `PEOPLE=50` in the
environment makes it quick.

## For whoever calls this

- Call `Postbox.replan(snapshot)` after anything changes: a lock, a setting, a health answer. It
  cancels what no longer passes.
- `Messenger.shown` when a card or question comes on screen, `answered` for what they did.
- `History` is saved by the caller through `save:`, in `History.file`.
- `WakeAlarm.plan(for:)` then `WakeAlarm.set(_:on:)`. A nil plan means leave the alarms as they are.
