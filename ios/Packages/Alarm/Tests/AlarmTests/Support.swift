import Foundation
import Promises
import StandIns

@testable import Alarm

/// iPhone, as far as Apple's pages describe it: a repeating alarm rings by the clock of where it is, a
/// dated one at its moment, and one that has rung goes from the list.
actor FakePhone: AlarmClock {
  private(set) var alarms: [UUID: Rings] = [:]
  private(set) var rung: [Date] = []
  var allowed: Bool? = true
  var takes = Int.max
  let theirs = UUID()

  init() { alarms[theirs] = .once(.distantFuture) }

  func isAllowed() -> Bool? { allowed }
  func held() -> [HeldAlarm]? { alarms.map { HeldAlarm(id: $0.key, rings: $0.value) } }
  func set(_ alarm: SetAlarm) -> Bool {
    guard allowed == true, alarms.count - 1 < takes else { return false }
    alarms[alarm.id] = alarm.rings
    return true
  }
  func cancel(_ id: UUID) { alarms[id] = nil }

  func allow(_ answer: Bool?) { allowed = answer }
  func take(_ most: Int) { takes = most }
  func loseEverything() { alarms = alarms.filter { $0.key == theirs } }
  var ours: Int { alarms.count - 1 }

  /// Lets time pass, and gives what rang. A phone that's off rings nothing.
  @discardableResult
  func pass(_ from: Date, to: Date, in calendar: Calendar, off: Bool = false) -> [Date] {
    var now: [Date] = []
    for (id, rings) in alarms where id != theirs {
      switch rings {
      case .once(let date):
        guard date <= to else { continue }
        alarms[id] = nil
        if date > from { now.append(date) }
      case .next(let time):
        let parts = DateComponents(hour: time.hour, minute: time.minute)
        guard
          let next = calendar.nextDate(after: from, matching: parts, matchingPolicy: .nextTime),
          next <= to
        else { continue }
        alarms[id] = nil
        now.append(next)
      case .weekly(let day, let time):
        let parts = DateComponents(hour: time.hour, minute: time.minute, weekday: day)
        var last = from
        while let next = calendar.nextDate(after: last, matching: parts, matchingPolicy: .nextTime),
          next <= to
        {
          now.append(next)
          last = next
        }
      }
    }
    if off || allowed != true { return [] }
    rung += now
    return now.sorted()
  }
}

let night = Night(year: 2026, month: 12, day: 23)

/// Someone with an alarm, at a time on one night. December 23, 2026 is a Wednesday.
func someone(
  _ hour: Int, _ minute: Int = 0, on night: Night = night, wake: TimeOfDay? = .init(7),
  weekend: TimeOfDay? = nil, person: Person = People.losesTrack,
  lock: TimeOfDay = .init(23, 10), choices: AlarmChoices = .init()
) -> Snapshot {
  let at = night.date(at: TimeOfDay(hour, minute), in: person.calendar) ?? .distantPast
  return snapshot(
    at, wake: wake, weekend: weekend, person: person, lock: lock, choices: choices)
}

func snapshot(
  _ now: Date, wake: TimeOfDay? = .init(7), weekend: TimeOfDay? = nil,
  person: Person = People.losesTrack, lock: TimeOfDay = .init(23, 10),
  choices: AlarmChoices = .init()
) -> Snapshot {
  let calendar = person.calendar
  func lines(_ time: TimeOfDay?) -> [PlanLine] {
    time.map { [PlanLine(.alarm, at: $0, reason: .theyChose)] } ?? []
  }
  var own = OwnState()
  own[.alarm] = choices
  return Snapshot(
    now: now, calendar: calendar,
    lock: LockStatus(.open, span: nil, apps: 6, unlocksLeft: 3, version: 1),
    usual: UsualHours(every: .init(lock: lock, unlock: wake ?? lock.adding(480))),
    plan: Plan(lines: lines(wake), from: .typed, weekend: weekend.map(lines)),
    sky: .toronto, allowed: [.alarms: true], own: own)
}

extension Snapshot {
  /// With what iPhone answered, as a page then reads it.
  func knowing(_ held: AlarmsHeld) -> Snapshot {
    var now = self
    now.facts[.alarmsHeld] = Fact(held, source: .told, asOf: self.now)
    return now
  }

  func clock(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }

  func after(days: Int, _ time: TimeOfDay) -> Date {
    night.adding(days, in: calendar).date(at: time, in: calendar) ?? .distantPast
  }
}

func moment(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12, year: Int = 2026) -> Date {
  let parts = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
  return People.losesTrack.calendar.date(from: parts) ?? .distantPast
}
