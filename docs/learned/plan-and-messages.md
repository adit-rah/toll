# Plan, offers, questions and messages

- **A yes goes to an offer that has ended or changed while the page was open.** A button answers what the page shows, by its id (`Screens/Sources/QuestionPages/Taps.swift`, `answer`; `Start/Tests/StartTests/Life/OfferStaysTests.swift`).
- **A yes changes a time the page never named** (an offer about locking that also moves the unlock). Name every time that will change, and check it against what the plan then does.
- **It says "that didn't go through" when it did.** One tap can carry several commands, and it may be the second tap on what the first one did. Say it only if none of it was done (`answersWhatsGone` in `Start/Sources/Start/AppHost.swift`).
- **What a page notes as it opens goes stale** when the app comes back, when a link leads to the page that's already on top, or a night passes. Keep nothing in the page: the tap gets what was drawn (`drawn:` in `Journey.tap`).
- **A line or a question leads nowhere.** Every question on home must be answerable by tapping (`Screens/Tests/WaysInTests/OfferWaysTests.swift`).
- **A fact is read and nothing writes it,** so whatever reads it shows nothing and nothing says why. `ios/scripts/check-facts.py` fails on a new one; its `EXCEPTIONS` are still unwritten, so don't build on them.
- **A part is merged and nothing in the running app calls it.** Run `ios/scripts/check-uncalled.py`, and connect it in the same change or list it with who will.
- **Reading the plan can write it.** For a moment that hasn't come yet use `peek`, which keeps nothing (`PlanEngine/Sources/PlanEngine/Planner.swift`).
- **The plan undoes a choice:** it locks a night someone skipped, paused or moved. A person's own choice for a night beats anything automatic.
- **A message reaches someone it shouldn't** (ill, away, a new baby, shifts). The gaps are small and quiet, so test the whole table, not the new case (`Messages/Tests/SafetyCheckTests`).
