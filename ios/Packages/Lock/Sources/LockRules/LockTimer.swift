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

  /// It hasn't begun, so starting it again wakes nobody now.
  func isAhead(of now: Date) -> Bool {
    if case .once(let span) = hours { span.lock > now } else { false }
  }

  /// Its hours that hold `now`.
  func current(at now: Date, in calendar: Calendar) -> Span? {
    switch hours {
    case .once(let span): return span.contains(now) ? span : nil
    case .daily(let from, let to):
      let night = Night(containing: now, in: calendar)
      return [0, -1, 1].lazy
        .compactMap { night.adding($0, in: calendar).span(lock: from, unlock: to, in: calendar) }
        .first { $0.contains(now) }
    }
  }
  func began(at now: Date, in calendar: Calendar) -> Date? {
    current(at: now, in: calendar)?.lock
  }

  /// iPhone's clock and ours can be a second apart. A call that comes just before the moment it was set
  /// for is for that moment, or nothing would look again until much later.
  func meant(at now: Date, in calendar: Calendar) -> Date {
    let soon = now + LockNumbers.justBefore
    let here = current(at: now, in: calendar)
    let next = current(at: soon, in: calendar)
    let look = here.flatMap { on in secondLook.map { on.lock + Double($0) * 60 } }
    return [next?.lock, here?.unlock, look].compactMap { $0 }.first { now < $0 && $0 <= soon }
      ?? now
  }

  /// Whether it wakes the lock once `end` has passed.
  func frees(_ end: Date, in calendar: Calendar) -> Bool {
    switch hours {
    case .once(let span): return span.unlock == end || span.lock == end || look == end
    case .daily(let from, let to):
      if calendar.timeZone.saysTwice(end) { return false }
      let time = TimeOfDay(end, in: calendar)
      return time == to || time?.adding(1) == from
    }
  }

  /// Whether it wakes the lock at this moment, however long the phone lies unused after it.
  func starts(at date: Date, in calendar: Calendar) -> Bool {
    switch hours {
    case .once(let span): span.lock == date || look == date
    case .daily(let from, _):
      !calendar.timeZone.saysTwice(date) && TimeOfDay(date, in: calendar) == from
    }
  }
  /// The moment of the second look, for a timer that runs once.
  private var look: Date? {
    guard case .once(let span) = hours else { return nil }
    return secondLook.map { span.lock + Double($0) * 60 }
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
  /// iPhone called for a timer and says there are none. Either that's no answer, or it forgot them all
  /// and the call is an old one. So nothing may lean on the ones known from before.
  var isUnsure = false

  private enum CodingKeys: String, CodingKey { case running, refused, doubts }

  func isRunning(_ name: String) -> Bool { running.contains { $0.timer.name == name } }

  func meant(by wake: LockWake, at now: Date, in calendar: Calendar) -> Date {
    guard case .timer(let name, _) = wake,
      let one = running.first(where: { $0.timer.name == name })
    else { return now }
    return one.timer.meant(at: now, in: calendar)
  }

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
