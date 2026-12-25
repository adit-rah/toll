import Foundation
import Messages
import Promises
import StandIns
import WidgetRules

let night = Night(year: 2026, month: 12, day: 23)

/// A moment on the pictures' night, on a person's own clock.
func at(_ hour: Int, _ minute: Int = 0, _ person: Person = People.losesTrack) -> Date {
  night.date(at: TimeOfDay(hour, minute), in: person.calendar) ?? .distantPast
}

func day(_ person: Person, at now: Date, wentOutside: Night? = nil) -> WidgetDay {
  WidgetDay(
    StandInPlan(person), at: now, calendar: person.calendar, usual: StandInLock(person).usual(),
    window: .rooftops, sky: .toronto, wentOutside: wentOutside)
}

func messages(_ person: Person, _ written: WidgetDay? = nil) -> Messenger {
  let calendar = person.calendar
  return Messenger(
    appName: "Name", plan: DayPlan(written, calendar: calendar), history: .init(),
    calendar: { calendar })
}

/// What the lock would have left at this moment.
func answer(
  _ person: Person, at now: Date, state: LockState? = nil, lasting: TimeInterval = 48 * 3600
) -> WidgetAnswer? {
  let lock = StandInLock(person)
  lock.pretend(state)
  return WidgetAnswer(
    lock.status(at: now), from: now, trueUntil: now.addingTimeInterval(lasting),
    zone: person.calendar.timeZone.identifier)
}

/// The app last ran that noon.
func inputs(_ person: Person, _ answer: WidgetAnswer?) -> WidgetInputs {
  WidgetInputs(answer: answer, day: day(person, at: at(12, 0, person)))
}

func card(
  _ person: Person = People.losesTrack, at now: Date, state: LockState? = nil
) -> WidgetCard {
  WidgetRule.card(
    at: now, in: person.calendar, inputs(person, answer(person, at: now, state: state)),
    messages(person))
}

/// Every state the lock can be in, at a moment.
func states(_ now: Date) -> [LockState?] {
  let soon = now.addingTimeInterval(3600)
  return [
    nil, .open, .due, .locked(.init(since: now)),
    .locked(.init(since: now, undoUntil: now.addingTimeInterval(8))),
    .waiting(opens: now.addingTimeInterval(30)),
    .unlocked(.fiveMinutes, locksAgain: now.addingTimeInterval(240)),
    .paused(.chosen, until: soon), .paused(.chosen, until: nil), .skipped,
    .broken(.accessOff), .broken(.appsGone), .broken(.timersRefused), .overdue(since: now),
    .notSetUp(.access), .notSetUp(.apps), .notSetUp(.times),
  ]
}

/// Words that claim something only the lock knows.
let aboutTheLock = ["lock", "paused", "tonight", "can’t"]

extension WidgetCard {
  var said: String { [lead, big, note].compactMap { $0 }.joined(separator: " ") }
}
