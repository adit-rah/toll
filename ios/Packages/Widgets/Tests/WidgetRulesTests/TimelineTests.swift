import Foundation
import Promises
import StandIns
import Testing
import WidgetRules

private func timeline(_ person: Person, from now: Date, lasting: TimeInterval = 48 * 3600)
  -> WidgetTimeline
{
  WidgetTimeline.make(
    from: now, in: person.calendar,
    inputs(person, answer(person, at: now, lasting: lasting)), messages(person))
}

/// What's on the screen between two entries is what the rule would say at that minute.
@Test(arguments: People.all.indices)
func everyEntryStaysTrueUntilTheNext(index: Int) {
  let person = People.all[index]
  let start = at(14, 7, person)
  let made = timeline(person, from: start)
  let written = inputs(person, answer(person, at: start))
  let words = messages(person)
  var index = 0
  var wrong: [String] = []
  var now = start
  while now < start.addingTimeInterval(24 * 3600) {
    while index + 1 < made.entries.count, made.entries[index + 1].at <= now { index += 1 }
    let drawn = made.entries[index].card
    let trueCards = WidgetRule.card(at: now, in: person.calendar, written, words)
    if drawn.said != trueCards.said || drawn.buttons != trueCards.buttons
      || drawn.padlock != trueCards.padlock
    {
      wrong.append("\(now): drew \(drawn.said), was \(trueCards.said)")
    }
    now.addTimeInterval(60)
  }
  #expect(wrong.isEmpty, "\(person.id): \(wrong.prefix(3))")
}

@Test func nothingDrawnAheadOutlastsTheLocksAnswer() {
  let now = at(23, 40)
  let made = timeline(People.losesTrack, from: now, lasting: 600)
  let until = now.addingTimeInterval(600)
  #expect(made.again == until)
  #expect(made.entries.last?.at == until)
  for entry in made.entries where entry.at >= until {
    #expect(entry.card.buttons.isEmpty && !entry.card.padlock && entry.card.span == nil)
  }
}

@Test func anAnswerThatEndsInSecondsStillDraws() {
  let made = timeline(People.losesTrack, from: at(21), lasting: 5)
  #expect(made.entries.count == 2)
  #expect(made.again == at(21).addingTimeInterval(5))
}

/// Both clock changes, where a night is 23 or 25 hours.
@Test(arguments: [(2027, 3, 13), (2027, 10, 30), (2027, 11, 6), (2027, 3, 27)])
func theClocksChangingLeavesEntriesInOrder(date: (Int, Int, Int)) {
  for person in People.all {
    let night = Night(year: date.0, month: date.1, day: date.2)
    let now = night.date(at: TimeOfDay(20, 0), in: person.calendar) ?? .distantPast
    let entries = timeline(person, from: now).entries
    #expect(zip(entries, entries.dropFirst()).allSatisfy { $0.at < $1.at })
    #expect(entries.first?.at == now)
    #expect(entries.count < 300, "\(person.id): \(entries.count) entries")
  }
}
