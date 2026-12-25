import Foundation
import Promises

/// What the lock has to start with so that nobody notices the change: the same times, the same apps,
/// and a lock that's on ends when it was going to.
public struct HandOver: Sendable, Equatable {
  /// From now on. While a lock runs these are the ones it was running with.
  public var chosen: EarlierApp.Chosen
  /// What was waiting for apps to unlock. Only set while a lock runs.
  public var later: EarlierApp.Chosen?
  /// Tonight's own times, when they aren't the usual ones.
  public var tonight: On?
  /// The night's lock that's on now, with the end it was given.
  public var night: On?
  public var daytimeOn: [DaytimeOn]
  /// Apps are open for a few minutes, and lock again then.
  public var opened: Opened?
  /// One date for each unlock already used this week, all within it.
  public var counted: [Date]
  /// Nothing new locks until then. An end of nil is until they turn it on. A lock in `night` still
  /// runs to its own end.
  public var paused: Paused?
  public var seen: [EarlierApp.Seen]

  public struct On: Sendable, Equatable {
    public let night: Night
    public let span: Span
  }

  public struct DaytimeOn: Sendable, Equatable {
    public let id: UUID
    public let span: Span
  }

  public struct Opened: Sendable, Equatable {
    public let from: Date
    public let until: Date
  }

  public struct Paused: Sendable, Equatable {
    public let from: Date
    public let until: Date?
  }
}

extension EarlierApp {
  /// `wasEnded` is whether they had ended the earlier lock themselves: then nothing is on, and nothing
  /// starts until they say so.
  public func handOver(at now: Date, in calendar: Calendar, wasEnded: Bool = false) -> HandOver {
    let paused = wasEnded ? HandOver.Paused(from: now, until: nil) : paused(at: now)
    // A lock that was on ran to its end, except one they had turned off.
    let isOff = wasEnded || paused != nil && stopped != .ranOut
    let on = isOff ? [] : running.filter { $0.until > now }
    let night = on.last { $0.daytime == nil }.map {
      nightOn(until: $0.until, at: now, in: calendar)
    }
    let today = Night(containing: now, in: calendar)
    let daytime = on.compactMap { on in
      on.daytime.map { HandOver.DaytimeOn(id: $0, span: daySpan($0, on.until, now, calendar)) }
    }
    let isLocked = night != nil || !daytime.isEmpty
    let chosen = isLocked ? chosen : later ?? chosen
    return HandOver(
      chosen: chosen, later: isLocked ? later : nil,
      tonight: night == nil ? changed(today, chosen, in: calendar) : nil, night: night,
      daytimeOn: daytime,
      opened: night == nil ? nil : opened(at: now),
      counted: counted(at: now, in: calendar), paused: paused, seen: seen)
  }

  private func paused(at now: Date) -> HandOver.Paused? {
    switch stopped {
    case .turnedOff(let since, let until):
      until.map { $0 <= now } == true ? nil : .init(from: min(since, now), until: until)
    case .ranOut: .init(from: now, until: nil)
    case nil: nil
    }
  }

  private func opened(at now: Date) -> HandOver.Opened? {
    opened.flatMap {
      $0.isNight && $0.from <= now && now < $0.until ? .init(from: $0.from, until: $0.until) : nil
    }
  }

  /// The lock that's on, from when that night was due to start.
  private func nightOn(until end: Date, at now: Date, in calendar: Calendar) -> HandOver.On {
    let today = Night(containing: now, in: calendar)
    let starts = [today, today.adding(-1, in: calendar)].compactMap { night in
      span(of: night, chosen, in: calendar).map { HandOver.On(night: night, span: $0) }
    }
    let begun = starts.first { $0.span.lock <= now && $0.span.unlock > now }
    return HandOver.On(
      night: begun?.night ?? today, span: Span(lock: begun?.span.lock ?? now, unlock: end))
  }

  private func daySpan(_ id: UUID, _ end: Date, _ now: Date, _ calendar: Calendar) -> Span {
    let from = chosen.daytime.first { $0.id == id }?.from
    let start = from.flatMap { from in
      let today = Night(containing: now, in: calendar)
      return [today, today.adding(-1, in: calendar)].lazy
        .compactMap { $0.date(at: from, in: calendar) }.first { $0 <= now }
    }
    return Span(lock: start ?? now, unlock: end)
  }

  /// When this night really locked, with the minutes it had then.
  private func span(of night: Night, _ chosen: Chosen, in calendar: Calendar) -> Span? {
    guard let hours = chosen.usual?.byWeekday[night.weekday(in: calendar)],
      let usual = night.span(lock: hours.lock, unlock: hours.unlock, in: calendar)
    else { return nil }
    let held = chosen == later
    let (before, after) = margins.minutes(on: night, changed: held, in: calendar)
    // The usual times already hold these. Only the difference moves tonight.
    let earlier = before - (held ? margins.before.next : margins.before.now)
    let longer = after - (held ? margins.after.next : margins.after.now)
    return Span(
      lock: usual.lock - Double(earlier * 60), unlock: usual.unlock + Double(longer * 60))
  }

  private func changed(_ night: Night, _ chosen: Chosen, in calendar: Calendar) -> HandOver.On? {
    guard let hours = chosen.usual?.byWeekday[night.weekday(in: calendar)],
      let usual = night.span(lock: hours.lock, unlock: hours.unlock, in: calendar),
      let real = span(of: night, chosen, in: calendar), real != usual, real.lock < real.unlock
    else { return nil }
    return HandOver.On(night: night, span: real)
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
