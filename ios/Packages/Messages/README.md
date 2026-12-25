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

## Who sees what

A message is removed when one of its topics is in its reader's row.

<!-- made from the code -->
| Situation | Topics removed |
| --- | --- |
| justTheLock | all but lockTime, lockFault, driving and what they asked for, friends' notes among it |
| troubleSleeping | comparison, earlierLock, nap, sleepLength, sleepTimes, test; goingBack loses its second line |
| healthCaution | earlierLock, nap, planChange, test; getUp loses its second line |
| newBaby | comparison, earlierLock, nap, planChange, question, reminder, sleepLength, sleepTimes, suggestion, test. With tonightOnly: comparison, nap, question, reminder, sleepLength, sleepTimes, suggestion, test |
| hardTime | earlierLock, nap, planChange, question, reminder, suggestion, test. With tonightOnly: question, reminder, suggestion |
| ill | earlierLock, nap, planChange, suggestion, test. With tonightOnly: earlierLock |
| away | earlierLock, nap, planChange, suggestion, test. With tonightOnly: none |
| shifts | comparison, earlierLock, nap, planChange, question, sleepLength, sleepTimes, suggestion, test |
| somethingBig | earlierLock, nap, planChange, suggestion, test. With tonightOnly: none |
| ramadan | earlierLock, nap, planChange, suggestion, test. With tonightOnly: none |
| veryShortNight | none: sleepLength gets the driving warning first |
<!-- end -->

Unless the plan says the health question was answered "no" (`HealthAnswer`), what a "yes" removes
from a message about an earlier lock, a nap, a test or getting up is removed too.

## Checks

`EveryRecipeTests` runs on everything in `Recipe.all`: a recipe fails if it never fires there, so add
whatever world it needs. It checks the wording (`Tests/MessagesTests/WordingRules.swift` is the one
place a fuller wording check goes), truth an hour late, the off switch, nothing at night and what the
safety check removes. `TopicTests` checks each sentence has the topic for what it says, and keeps
`Tests/MessagesTests/Situations.txt`, every message against every situation: a new message changes
it, so read the change before committing. `SimulationTests` runs 150 made-up people for 60 days, and
1,000 with `PEOPLE=1000`, which is for a nightly run.

## For whoever calls this

- Call `Postbox.replan(snapshot)` after anything changes: a lock, a setting, a health answer. It
  cancels what no longer passes.
- `Messenger.shown` when a card, a question or a gift comes on screen, `answered` for what they did,
  `.yes` also for a card they tapped or followed. An untouched card shows less.
- `Messenger.note(for:)` is a friend's note to draw in the app, including one that made no
  notification.
- A `Messenger` is made with the plan (`plan:`), which says where the health question stands.
- Held notifications carry "Send fewer" (`Planned.fewer`): that kind comes half as often, and said
  twice it stops. Lock faults and the driving warning carry none.
- A Settings switch is `History.turn(_:on:)`. Turning one on again undoes "Send fewer".
- A question or reminder they set up themselves ("Ask me each day") is also about `theyAsked`, so
  "just the lock", shifts and the rest don't take it from them.
- Hand every command a tap sends to `heard`. A message answered or put off isn't shown again that
  day, anywhere. A page with an offer on it says `.answer(message: "offer", .notNow)` for "Not now".
- `History` is saved by the caller through `save:`, in `History.file`.
- `WakeAlarm.update(clock, for: snapshot)` after anything changes.
