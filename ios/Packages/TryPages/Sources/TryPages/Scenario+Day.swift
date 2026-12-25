import Foundation
import Promises
import TheDay

extension Scenario {
  public enum DayState: String, CaseIterable, Sendable {
    /// iPhone has said yes, and nobody has said which calendar is work.
    case choosing = "day-choosing"
    /// Work is chosen, and today has events in it.
    case busy = "day-busy"
    /// The 10 minutes have just begun.
    case timer = "day-timer"

    func stand(_ now: inout Snapshot) {
      let start = now.calendar.startOfDay(for: now.now)
      func event(_ from: TimeOfDay, _ to: TimeOfDay) -> DateInterval {
        DateInterval(
          start: start.addingTimeInterval(Double(from.minutes) * 60),
          end: start.addingTimeInterval(Double(to.minutes) * 60))
      }
      var kept = DayKept()
      if self != .choosing { kept.carryOut(.pick(.calendar("w")), at: now.now, in: now.calendar) }
      if self == .timer { kept.carryOut(.startTimer, at: now.now, in: now.calendar) }
      now.allowed[.calendar] = true
      now.allowed[.alarms] = true
      now.own.day = DayNow(
        kept: kept,
        calendars: [
          NamedCalendar(id: "w", name: "Work"), NamedCalendar(id: "h", name: "Home"),
          NamedCalendar(id: "b", name: "Birthdays"),
        ],
        busy: self == .choosing
          ? []
          : [
            event(.init(9, 0), .init(11, 0)), event(.init(11, 30), .init(14, 0)),
            event(.init(15, 20), .init(18, 0)),
          ])
    }
  }
}
