import Foundation
import Promises
import StandIns
import Testing
import WidgetRules

@Test func lockedSaysUntilWhenWithAPadlockAndNoButton() {
  let shown = card(at: at(23, 40), state: .locked(.init(since: at(23, 10))))
  #expect(shown.lead == "Apps locked until")
  #expect(shown.big == "7:00 am")
  #expect(shown.padlock)
  #expect(shown.buttons.isEmpty)
}

@Test func aLockJustMadeByHandCanBeTakenBack() {
  let now = at(21)
  let shown = card(
    at: now,
    state: .locked(.init(since: now, undoUntil: now.addingTimeInterval(8))))
  #expect(shown.buttons.first?.tap == .undo)
}

@Test func theLastHourOffersToLockNow() {
  let shown = card(at: at(22, 30))
  #expect(shown.buttons.first?.tap == .lockNow)
  #expect(shown.buttons.first?.label == "Lock now")
}

@Test func theEveningSaysWhenAppsLock() {
  let shown = card(at: at(18, 20))
  #expect(shown.lead == "Apps lock at")
  #expect(shown.big?.hasSuffix("pm") == true)
  #expect(!shown.padlock)
}

@Test func whatIsBrokenOpensTheAppAndSaysSo() {
  let shown = card(at: at(18, 20), state: .broken(.accessOff))
  #expect(shown.said.hasPrefix("Name can’t lock"))
  #expect(shown.buttons.first?.tap == .open("tonight"))
}

/// Nothing on a widget unlocks, and nothing is asked once the night has begun, whoever it is and
/// whatever state the lock is in.
@Test func noCardUnlocksAndNoneAsksAtNight() {
  for person in People.all {
    for half in 0..<48 {
      let now = at(12, 0, person).addingTimeInterval(Double(half) * 1800)
      for state in states(now) {
        let shown = card(person, at: now, state: state)
        for tap in shown.buttons.map(\.tap) {
          if case .locked = state { #expect(tap == .undo, "\(person.id) \(half) \(shown.said)") }
          switch tap.command {
          case .lock(.lockNow), .lock(.undo), .lock(.resume), .evening(.iWentOutside), .open,
            .answer, .plan:
            break
          default: Issue.record("\(tap.text) is on a widget")
          }
        }
      }
    }
  }
}

/// With no answer, or one that can't be believed, nothing is said that only the lock knows.
@Test(arguments: People.all.indices)
func withoutTheLocksAnswerTheCardSaysNothingOfTheLock(index: Int) {
  let person = People.all[index]
  for half in 0..<48 {
    let now = at(12, 0, person).addingTimeInterval(Double(half) * 1800)
    let good = answer(person, at: now)
    let stale = answer(person, at: now.addingTimeInterval(-7200), lasting: 3600)
    let ahead = answer(person, at: now.addingTimeInterval(7200))
    let elsewhere = good.flatMap {
      WidgetAnswer($0.status, from: $0.from, trueUntil: $0.trueUntil, zone: "Pacific/Chatham")
    }
    for unbelieved in [nil, stale, ahead, elsewhere] {
      let shown = WidgetRule.card(
        at: now, in: person.calendar, inputs(person, unbelieved), messages(person))
      let said = shown.said.lowercased()
      #expect(!shown.padlock && shown.buttons.isEmpty && shown.span == nil, "\(said)")
      #expect(!aboutTheLock.contains { said.contains($0) }, "\(person.id): \(said)")
      #expect(shown.opens == .tonight || !said.isEmpty)
    }
  }
}

@Test func aSentenceIsSetAsSmallWordsOverALargeTime() {
  let cases: [(Date, LockState?, String, String)] = [
    (at(18, 20), .paused(.chosen, until: at(7).addingTimeInterval(86_400)), "paused until", ""),
    (at(18, 20), nil, "Apps lock at", "pm"),
  ]
  for (now, state, lead, end) in cases {
    let shown = card(at: now, state: state)
    #expect(shown.lead?.contains(lead) == true, "\(shown.said)")
    #expect(shown.big?.hasSuffix(end) != false)
  }
}

/// Without a day of the plan's, or with one that's run out, there's the window and nothing else.
@Test func withNeitherAnswerNorDayTheCardIsTheWindowAlone() {
  let person = People.losesTrack
  let late = at(18, 20).addingTimeInterval(9 * 86_400)
  for now in [at(18, 20), late] {
    var given = inputs(person, nil)
    if now == at(18, 20) { given.day = nil }
    #expect(
      WidgetRule.card(at: now, in: person.calendar, given, messages(person)) == WidgetCard())
  }
}

@Test func goOutsideIsGoneOnceTheyHaveBeen() {
  let person = People.losesTrack
  let now = at(12, 0).addingTimeInterval(19 * 3600 + 600)
  var given = inputs(person, answer(person, at: now))
  let words = messages(person, given.day)
  let before = WidgetRule.card(at: now, in: person.calendar, given, words)
  #expect(before.buttons.first?.tap == .imOutside, "\(before.said)")
  given.day = day(
    person, at: at(12, 0), wentOutside: Night(containing: now, in: person.calendar))
  #expect(
    WidgetRule.card(at: now, in: person.calendar, given, words).buttons.first?.tap != .imOutside)
}

/// Each of the twelve has a card through the whole day, and the evening always says something.
@Test(arguments: People.all.indices)
func everyoneHasSomethingToReadInTheEvening(index: Int) {
  let person = People.all[index]
  let shown = card(person, at: at(12, 0, person).addingTimeInterval(6 * 3600))
  #expect(shown.lead != nil, "\(person.id)")
}
