import Foundation
import Promises

@testable import ShopRules

var calendar: Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}

func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
  calendar.date(
    from: DateComponents(year: 2027, month: month, day: day, hour: hour, minute: minute))
    ?? .distantPast
}

let usual = UsualHours(every: .init(lock: TimeOfDay(23, 10), unlock: TimeOfDay(7)))

func open(_ span: Span? = nil, _ state: LockState = .open) -> LockStatus {
  LockStatus(state, span: span, apps: 6, unlocksLeft: nil, version: 1)
}

func at(_ now: Date, _ lock: LockStatus = open(), usual hours: UsualHours? = usual) -> ShopMoment {
  ShopMoment(now: now, lock: lock, usual: hours, calendar: calendar)
}

let lake = WindowID(rawValue: "lake")
let rain = WindowID(rawValue: "rain")

func nights(_ count: Int, from start: Int = 1) -> [PastNight] {
  (0..<count).map { offset in
    let night = Night(year: 2027, month: 1, day: start).adding(offset, in: calendar)
    let record = NightRecord(
      night: night, planned: nil, start: .onTime, end: .onTime, version: 1)
    return PastNight(night, record)
  }
}
