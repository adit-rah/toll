import Foundation
import Promises
import StandIns
import Testing
import WidgetRules

/// The picture's light goes where Tonight's does.
@Test func theLightIsTheNightsUntilItsLockAndGoneWhenNothingWillLock() {
  let now = at(18, 20)
  #expect(card(at: now).sky?.lock == at(23, 10))
  let none: [LockState] = [
    .skipped, .paused(.chosen, until: nil), .broken(.accessOff), .notSetUp(.times),
  ]
  for state in none {
    #expect(card(at: now, state: state).sky == nil, "\(state)")
  }
}

/// For half an hour after the unlock it's still the night that ended, so its light comes up. It's
/// drawn from what the lock wrote down of that night, and the words still go by the next one.
@Test func afterTheUnlockTheLightComesUp() throws {
  let person = People.losesTrack
  let unlock = at(7).addingTimeInterval(86_400)
  let last = Span(lock: at(23), unlock: unlock)
  func written(at now: Date) throws -> WidgetAnswer {
    var left = try #require(answer(person, at: now, state: .open))
    left.lastNight = last
    return left
  }
  func shown(at now: Date) throws -> WidgetCard {
    WidgetRule.card(
      at: now, in: person.calendar, inputs(person, try written(at: now)), messages(person))
  }
  let during = try shown(at: unlock.addingTimeInterval(300))
  #expect(during.sky == last && during.span != last)
  #expect(try shown(at: unlock.addingTimeInterval(1800)).sky != last)
  let now = unlock.addingTimeInterval(-60)
  let made = WidgetTimeline.make(
    from: now, in: person.calendar, inputs(person, try written(at: now)), messages(person))
  let drawn = made.entries.map(\.at)
  for after in [8.0, 30] {
    #expect(drawn.contains(unlock.addingTimeInterval(after * 60)), "\(after) minutes")
  }
}

/// Only the button that goes on is filled: one that takes back or skips never is.
@Test func aWayBackIsNeverTheFilledButton() {
  let now = at(21)
  let undo = card(at: now, state: .locked(.init(since: now, undoUntil: now.addingTimeInterval(8))))
  #expect(undo.buttons.map(\.filled) == [false])
  #expect(card(at: at(22, 30)).buttons.first?.filled == true)
}
