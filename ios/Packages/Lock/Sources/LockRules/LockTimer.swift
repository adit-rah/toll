import Foundation
import Promises

/// One thing to wake for. The name says all of it, so two with the same name are the same timer, and
/// stopping an old one never stops a new one.
public struct LockTimer: Codable, Equatable, Sendable {
  public enum Hours: Codable, Equatable, Sendable {
    case daily(from: TimeOfDay, to: TimeOfDay)
    case once(Span)
  }
  public var name: String
  public var hours: Hours
  /// A second look this many minutes after it starts, in case the first never came.
  public var secondLook: Int?

  /// When it last began, at `now`. Nil when now is outside it.
  func began(at now: Date, in calendar: Calendar) -> Date? {
    switch hours {
    case .once(let span): return span.contains(now) ? span.lock : nil
    case .daily(let from, let to):
      let night = Night(containing: now, in: calendar)
      return [night.adding(-1, in: calendar), night, night.adding(1, in: calendar)]
        .compactMap { $0.span(lock: from, unlock: to, in: calendar) }
        .first { $0.contains(now) }?.lock
    }
  }

  /// Whether it wakes the lock once `end` has passed.
  func frees(_ end: Date, in calendar: Calendar) -> Bool {
    switch hours {
    case .once(let span): return span.unlock == end || span.lock == end
    case .daily(let from, let to):
      let time = TimeOfDay(end, in: calendar)
      return time == to || time?.adding(1) == from
    }
  }

  /// Whether it wakes the lock at this moment, however long the phone lies unused after it.
  func starts(at date: Date, in calendar: Calendar) -> Bool {
    switch hours {
    case .once(let span): span.lock == date
    case .daily(let from, _): TimeOfDay(date, in: calendar) == from
    }
  }
}

extension TimeOfDay {
  /// Nil for a moment that isn't on a whole minute.
  init?(_ date: Date, in calendar: Calendar) {
    let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
    guard parts.second == 0, let hour = parts.hour, let minute = parts.minute else { return nil }
    self.init(hour, minute)
  }

  var digits: String {
    let all = hour * 100 + minute
    return String(repeating: "0", count: max(0, 4 - "\(all)".count)) + "\(all)"
  }
}

/// Which timers iPhone took, and which it has been heard from.
struct TimerBook: Codable, Equatable, Sendable {
  struct Running: Codable, Equatable, Sendable {
    var timer: LockTimer
    var since: Date
    var heard: Date?
  }
  var running: [Running] = []
  var refused: [String] = []
  /// Timers that should have been heard by then. Certain only a little later, because iPhone can take
  /// a moment.
  var doubts: [String: Date] = [:]

  func isRunning(_ name: String) -> Bool { running.contains { $0.timer.name == name } }

  mutating func hear(_ wake: LockWake, at now: Date) {
    guard case .timer(let name, _) = wake else { return }
    doubts[name] = nil
    if let index = running.firstIndex(where: { $0.timer.name == name }) {
      running[index].heard = now
    }
  }

  /// The timers iPhone should have used to wake the lock and didn't. The phone is in use now, since
  /// something is asking.
  mutating func missed(at now: Date, in calendar: Calendar) -> [String] {
    doubts = doubts.filter { isRunning($0.key) }
    var missed: [String] = []
    for one in running {
      let name = one.timer.name
      if let doubt = doubts[name], now.timeIntervalSince(doubt) >= LockNumbers.onTime {
        missed.append(name)
        doubts[name] = nil
      } else if doubts[name] == nil, let began = one.timer.began(at: now, in: calendar),
        one.since < began, one.heard.map({ $0 < began }) ?? true,
        now.timeIntervalSince(began) > LockNumbers.onTime
      {
        doubts[name] = now
      }
    }
    return missed
  }
}
