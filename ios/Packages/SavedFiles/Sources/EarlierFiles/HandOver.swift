import Foundation
import Promises

/// What the new lock starts with.
public struct HandOver: Sendable, Equatable {
  public var chosen: EarlierApp.Chosen
  /// One date for each unlock already used this week, all within it.
  public var counted: [Date]
  /// Nothing locks until then. An end of nil is until they turn it on.
  public var paused: Paused?

  public struct Paused: Sendable, Equatable {
    public let from: Date
    public let until: Date?
  }
}

extension EarlierApp {
  /// `wasEnded` is whether they had ended the earlier lock themselves: then nothing locks until they
  /// say so. In the middle of a night's hours nothing locks either, until the next lock time.
  public func handOver(at now: Date, in calendar: Calendar, wasEnded: Bool = false) -> HandOver {
    let night = goingOn(at: now, in: calendar)
    let off = stopped.flatMap { off in off.until.map { $0 > now } ?? true ? off : nil }
    let isForGood = wasEnded || off != nil && off?.until == nil
    let until = [night, off?.until].compactMap(\.self).max()
    return HandOver(
      chosen: chosen, counted: counted(at: now, in: calendar),
      paused: isForGood || until != nil ? .init(from: now, until: isForGood ? nil : until) : nil)
  }

  /// The end of the hours that are on at this moment.
  private func goingOn(at now: Date, in calendar: Calendar) -> Date? {
    let today = Night(containing: now, in: calendar)
    return [today, today.adding(-1, in: calendar)].compactMap { night in
      chosen.usual?.byWeekday[night.weekday(in: calendar)].flatMap {
        night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
      }
    }.first { $0.lock <= now && now < $0.unlock }?.unlock
  }

  /// The week turned on Monday at noon then too, so this week's number carries over.
  private func counted(at now: Date, in calendar: Calendar) -> [Date] {
    guard let spent, spent.count > 0 else { return [] }
    let night = Night(containing: now, in: calendar)
    let monday = night.adding(-((night.weekday(in: calendar) + 5) % 7), in: calendar)
    guard let begins = monday.date(at: TimeOfDay(12), in: calendar),
      calendar.startOfDay(for: begins) <= spent.week
    else { return [] }
    return Array(repeating: now, count: min(spent.count, 7))
  }
}
