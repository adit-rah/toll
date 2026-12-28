import Foundation
import Promises
import Testing

/// Set up, then "Something's changed".
@MainActor private func someoneWhose(_ what: String, from date: DateComponents) async -> Someone {
  let someone = Someone(hour: 20)
  someone.now = someone.iPhone.calendar.date(from: date) ?? someone.now
  await someone.launch()
  var dice = LifeDice(state: 1)
  await someone.setUp(&dice)
  someone.open(PageID("something-changed"))
  await someone.act(.choose("changed", what))
  if what == "ramadan" {
    someone.open(PageID("ramadan"))
    await someone.tap("save")
  }
  return someone
}

/// Both are told Dusk won't ask: "No questions" and "asks nothing about your nights". Home keeps to
/// it. Sleep, then Weekly reviews, doesn't.
@MainActor @Test(arguments: ["baby", "ramadan", "hard-time", "ill"])
func theWeeklyReviewAsksNothingWhenDuskIsQuiet(_ what: String) async {
  let march = DateComponents(year: 2026, month: 3, day: 3, hour: 20)
  let beforeRamadan = DateComponents(year: 2027, month: 2, day: 2, hour: 20)
  let someone = await someoneWhose(what, from: what == "baby" ? march : beforeRamadan)
  for _ in 0..<13 {
    someone.wait(till: 12)
    await someone.front()
  }
  someone.open(.tonight)
  someone.show(.sleep)
  await someone.tap("reviews")
  let questions = (someone.page?.shown ?? []).filter { $0.hasSuffix("?") }
  #expect(questions.isEmpty, "\(questions)")
}
