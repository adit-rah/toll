import Foundation
import Promises

/// The one thing a wake needs when it can't read the rest: until when apps are locked.
public struct LockSpare: Codable, Equatable, Sendable {
  public var until: Date?
  public init(until: Date?) { self.until = until }
}

extension LockBook {
  /// The file was lost and iPhone still holds apps shut. That lock goes on to the end that was written
  /// down for it, or to the usual unlock time, which the names of the running timers still hold, or as
  /// long as any lock may. It can be opened as always.
  mutating func startAfterLoss(
    _ spare: LockSpare?, _ timers: [String], at now: Date, in calendar: Calendar
  ) {
    note(.fileLost, at: now)
    appsVoid = true
    let last = now + LockNumbers.longest
    let end = min(spare?.until ?? Self.nextUnlock(timers, after: now, in: calendar) ?? last, last)
    guard end > now else { return }
    night = NightOn(
      night: Night(containing: now, in: calendar), span: Span(lock: now, unlock: end), since: now)
  }

  /// The first of the usual unlock times still to come.
  private static func nextUnlock(_ timers: [String], after now: Date, in calendar: Calendar)
    -> Date?
  {
    let today = Night(containing: now, in: calendar)
    return timers.compactMap(TimeOfDay.init(unlockIn:)).flatMap { time in
      [0, 1].compactMap { today.adding($0, in: calendar).date(at: time, in: calendar) }
    }.filter { $0 > now }.min()
  }
}

extension TimeOfDay {
  /// From a night timer's name, such as "night.2310-0700".
  init?(unlockIn name: String) {
    guard name.hasPrefix("night."), let end = name.split(separator: "-").last, end.count == 4,
      let number = Int(end), number / 100 < 24, number % 100 < 60
    else { return nil }
    self.init(number / 100, number % 100)
  }
}
