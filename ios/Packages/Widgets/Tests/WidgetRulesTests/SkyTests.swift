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

/// For half an hour after the unlock it's still the night that ended, so its light comes up. Only
/// the picture: the words go by the lock's own next span.
@Test func afterTheUnlockTheLightComesUp() {
  let person = People.losesTrack
  let unlock = at(7).addingTimeInterval(86_400)
  let during = card(at: unlock.addingTimeInterval(300), state: .open)
  #expect(during.sky?.unlock == unlock && during.span?.unlock != unlock)
  #expect(card(at: unlock.addingTimeInterval(1800), state: .open).sky?.unlock != unlock)
  let now = unlock.addingTimeInterval(-60)
  let made = WidgetTimeline.make(
    from: now, in: person.calendar, inputs(person, answer(person, at: now, state: .open)),
    messages(person))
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

/// Locked early, the light is down from the tap, not at the time it would have locked.
@Test func lockingEarlyTakesTheLightDown() {
  let person = People.losesTrack
  let now = at(21)
  let status = StandInLock(person).would(.lockNow(from: .app), at: now).status
  let answer = WidgetAnswer(
    status, from: now, trueUntil: now.addingTimeInterval(3600),
    zone: person.calendar.timeZone.identifier)
  let shown = WidgetRule.card(
    at: now, in: person.calendar, inputs(person, answer), messages(person))
  #expect(status.isLocked && shown.sky?.lock == now)
}
