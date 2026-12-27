import Foundation
import Promises

/// Before a page offers a button or says what a tap does, it asks the lock.
extension Snapshot {
  public func answer(_ command: LockCommand) -> LockAnswer { would?(command) ?? .done(lock) }

  /// How things would stand if the lock took it now. Nil when it would refuse.
  public func after(_ command: LockCommand) -> LockStatus? {
    if case .refused = answer(command) { return nil }
    return answer(command).status
  }

  /// What "Lock apps now" would lock, when it would lock at once.
  var lockNowWould: Span? {
    guard let after = after(.lockNow(from: .app)), after.isLocked else { return nil }
    return after.span
  }

  /// A clock time, with its day when that isn't today.
  func when(_ date: Date) -> String {
    calendar.isDate(date, inSameDayAs: now) ? clock(date) : "\(day(date)) at \(clock(date))"
  }

  /// `when`, to follow a verb: "at 3:00 pm", "tomorrow at 3:00 pm".
  func atWhen(_ date: Date) -> String {
    calendar.isDate(date, inSameDayAs: now) ? "at \(clock(date))" : when(date)
  }

  /// A lock that's about to be over is too short for iPhone to time, so none starts now.
  var isNearlyUnlock: Bool {
    let nights = [-1, 0].compactMap { offset -> Date? in
      let one = night.adding(offset, in: calendar)
      return hours(of: one).flatMap {
        one.span(lock: $0.lock, unlock: $0.unlock, in: calendar)?.unlock
      }
    }
    let ends = nights + [lock.span?.unlock].compactMap { $0 }
    return ends.contains { (0...Numbers.shortestLockSeconds).contains($0.timeIntervalSince(now)) }
  }

  /// Inside the hours of a night's lock, chosen or usual.
  var isInNightHours: Bool {
    [-1, 0].contains { offset in
      let one = night.adding(offset, in: calendar)
      let span = hours(of: one).flatMap {
        one.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
      }
      return span?.contains(now) == true
    }
  }

  /// The daytime locks that are on, named, with when the last of them ends.
  var stillShut: (names: String, until: Date)? { Self.shut(lock) }

  static func shut(_ status: LockStatus) -> (names: String, until: Date)? {
    guard let until = status.daytime.map(\.until).max() else { return nil }
    return (status.daytime.map(\.name).joined(separator: " and "), until)
  }
}
