import Testing
import Words

/// A count with its noun is a count, not a time of day.
@Test(arguments: [
  "It still works after 3 unlocks.", "After 3 months you can correct it.",
  "The next one comes after 12 more nights.",
])
func aCountIsNotATime(text: String) {
  #expect(!WordCheck.faults(in: text, at: .text).contains(.bareNumber))
}

@Test(arguments: ["It’s the view from here.", "That’s a long night.", "There’s a ship."])
func itIsStaysItAtTheStartOfASentence(text: String) {
  #expect(!WordCheck.faults(in: text, at: .text).contains(.nounIs))
}

@Test(arguments: [
  ("Your apps open at 7:00 am", Place.text), ("Your apps are now open", .text),
  ("Loop is open", .text), ("Apps are closed", .text), ("Loop's locked", .text),
  ("Turn off Dusk", .button), ("Mute Sam", .button), ("Send a message", .button),
  ("Connect with a friend", .button), ("Sunday check-in", .label), ("Your Sunday visit", .label),
  ("The app won’t help you", .text),
  ("It only takes a minute", .text), ("It takes a few seconds", .text),
  ("Just 2 minutes to set up", .text), ("Quick and easy setup", .text),
  ("One app will lock", .text), ("A few apps lock at night", .text), ("Six locks a week", .text),
  ("You slept 7h13m", .text), ("Results on January 9th", .text),
  ("Sam is sleeping", .friend), ("Sam went to sleep", .friend), ("Sam’s in bed", .friend),
  ("Apps lock in 1 h 10 min", .widget), ("10 min until the lock", .widget),
])
func theStandardSaysNo(text: String, place: Place) {
  #expect(!WordCheck.faults(in: text, at: place).isEmpty)
}
