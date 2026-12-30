import Foundation
import Pages
import Promises

/// The day so far, from when apps unlocked: work by the calendar they picked, free time by the plan,
/// and everything else. What everything else was isn't guessed at.
public struct WhereItWent: Sendable, Equatable {
  public struct Slice: Sendable, Equatable {
    public let kind: DaySlice.Kind
    public let minutes: Int
  }

  public let from: Date
  public let to: Date
  /// From left to right.
  public let slices: [Slice]
  /// Whether work is known. Without it, nothing may say how much there was.
  public let knowsWork: Bool

  public func minutes(_ kind: DaySlice.Kind) -> Int {
    slices.filter { $0.kind == kind }.reduce(0) { $0 + $1.minutes }
  }

  public init(_ now: Snapshot) {
    let day = now.own.day
    let from = Self.starts(now)
    let minutes = max(0, Int(now.now.timeIntervalSince(from) / 60))
    knowsWork = now.allowed[.calendar] == true && day?.work != nil
    self.from = from
    to = from.addingTimeInterval(Double(minutes) * 60)
    // In whole minutes from the start, so the three always add up to the day.
    func cut(_ some: [DateInterval]) -> [Range<Int>] {
      joined(some).compactMap { one in
        let start = min(max(0, Int(one.start.timeIntervalSince(from) / 60)), minutes)
        let end = min(max(0, Int(one.end.timeIntervalSince(from) / 60)), minutes)
        return start < end ? start..<end : nil
      }
    }
    var kinds = Array(repeating: DaySlice.Kind.other, count: minutes)
    for range in cut(Self.free(now)) { for minute in range { kinds[minute] = .free } }
    // A meeting in the middle of free time was a meeting.
    if knowsWork { for range in cut(day?.busy ?? []) { for m in range { kinds[m] = .work } } }
    var slices: [Slice] = []
    for kind in kinds {
      let before = slices.last.flatMap { $0.kind == kind ? $0.minutes : nil }
      if before != nil { slices.removeLast() }
      slices.append(Slice(kind: kind, minutes: (before ?? 0) + 1))
    }
    self.slices = slices
  }

  /// When apps last unlocked, by the usual times.
  private static func starts(_ now: Snapshot) -> Date {
    let calendar = now.calendar
    let ahead = Snapshot.tonightsNight(at: now.now, usual: now.usual, calendar: calendar)
    let before = ahead.adding(-1, in: calendar)
    if let hours = now.usual?.byWeekday[before.weekday(in: calendar)],
      let span = before.span(lock: hours.lock, unlock: hours.unlock, in: calendar),
      span.unlock <= now.now
    {
      return span.unlock
    }
    let morning = date(now.now, in: calendar).adding(-1, in: calendar)
    return min(morning.date(at: Numbers.countedFrom, in: calendar) ?? now.now, now.now)
  }

  private static func free(_ now: Snapshot) -> [DateInterval] {
    (now.tonight?.lines ?? []).compactMap { line in
      guard line.line.kind == .freeTime, let end = line.ends, line.at < end else { return nil }
      return DateInterval(start: line.at, end: end)
    }
  }

  static let notTold: Situation = [
    .justTheLock, .newBaby, .hardTime, .ill, .away, .shifts, .somethingBig,
  ]

  /// Once a week, in the evening of a day with work in it.
  public static func mayTell(_ now: Snapshot) -> Bool {
    guard let day = now.own.day, !now.lock.isNight, now.situation.isDisjoint(with: notTold),
      let lock = now.lock.span?.lock, now.now < lock,
      lock.timeIntervalSince(now.now) <= Double(Numbers.evening) * 60
    else { return false }
    let today = date(now.now, in: now.calendar)
    if let last = day.kept.looked,
      last.adding(Numbers.nightsBetween, in: now.calendar) > today
    {
      return false
    }
    return WhereItWent(now).minutes(.work) >= Numbers.leastWork
  }
}
