import Foundation
import Promises
import StandIns
import Testing
import WidgetRules
import Words

private let person = People.losesTrack
private let hours = Format.range(TimeOfDay(23, 10), TimeOfDay(7))

/// The lock's answer from before the lock, which stops being true at the lock time.
private func last(_ state: LockState? = nil) -> WidgetAnswer? {
  answer(person, at: at(22, 50), state: state, lasting: 20 * 60)
}

private func shown(at now: Date, _ answer: WidgetAnswer?) -> WidgetCard {
  WidgetRule.card(at: now, in: person.calendar, inputs(person, answer), messages(person))
}

@Test(arguments: [0, 1, 4])
func theHoursStayWhileTheLockHasYetToSay(minutes: Int) {
  let now = at(23, 10 + minutes)
  for held in [last(), nil] {
    let card = shown(at: now, held)
    #expect(card.said == hours)
    #expect(card.voice == hours)
    #expect(!card.padlock)
    #expect(card.buttons.isEmpty)
  }
}

@Test func afterAFewMinutesItSaysNothingOfTheLock() {
  for held in [last(), nil] {
    #expect(shown(at: at(23, 15), held).said == "")
  }
}

@Test func noHoursAreBridgedForANightThatWasNotToLock() {
  #expect(shown(at: at(23, 10), last(.broken(.accessOff))).said == "")
  #expect(shown(at: at(23, 10), last(.paused(.chosen, until: nil))).said == "")
}

@Test func theTimelineCarriesTheHoursAndThenDropsThem() {
  let made = WidgetTimeline.make(
    from: at(22, 50), in: person.calendar, inputs(person, last()), messages(person))
  let at2310 = made.entries.last { $0.at <= at(23, 10) }
  let after = made.entries.last { $0.at <= at(23, 16) }
  #expect(at2310?.card.said == hours)
  #expect(after?.card.said == "")
}
