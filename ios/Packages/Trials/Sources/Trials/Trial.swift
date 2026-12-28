import Foundation
import Promises

/// One test, from its first day until someone has decided. A day and the night after it are one
/// `Night`: the day of December 30 is the night that starts that evening.
public struct Trial: Codable, Sendable, Equatable {
  public enum Side: String, Codable, Sendable { case first, second }

  public enum Ended: String, Codable, Sendable {
    case byThem
    /// A pause, an illness, a trip, or a change of any kind that makes the nights unlike each other.
    case somethingChanged
  }

  public let pair: Pair
  public let starts: Night
  /// One for each day. A day left out puts its own at the end.
  public private(set) var order: [Side]
  public internal(set) var leftOut: [Night]
  /// Nights they deleted, which are never read again.
  private(set) var deleted: [Night] = []
  /// When they fell asleep, for each night that's known.
  public internal(set) var sleeps: [SleepStart]
  public private(set) var ended: Ended?
  /// What they wanted to keep. Nil until they've said, and empty for "Neither".
  public private(set) var kept: [Habit]?
  /// Nil for a 10-day test, which keeps its own rules to its end.
  public internal(set) var until: UntilClear?

  /// The first day is the one ahead, so nothing already done today counts.
  public init(_ pair: Pair, starts: Night, using dice: inout some RandomNumberGenerator) {
    let each = Numbers.daysOfEach
    self.pair = pair
    self.starts = starts
    var days: [Side] =
      Array(repeating: .first, count: each) + Array(repeating: .second, count: each)
    // Every order is as likely as any other.
    for left in days.indices.dropFirst().reversed() {
      days.swapAt(left, Int(dice.next(upperBound: UInt64(left + 1))))
    }
    order = days
    leftOut = []
    sleeps = []
  }

  init(_ pair: Pair, starts: Night, order: [Side], until: UntilClear) {
    self.pair = pair
    self.starts = starts
    self.order = order
    self.until = until
    leftOut = []
    sleeps = []
  }

  public init(from decoder: any Decoder) throws {
    let from = try decoder.container(keyedBy: CodingKeys.self)
    pair = try from.decode(Pair.self, forKey: .pair)
    starts = try from.decode(Night.self, forKey: .starts)
    order = try from.decode([Side].self, forKey: .order)
    leftOut = try from.decodeIfPresent([Night].self, forKey: .leftOut) ?? []
    sleeps = try from.decodeIfPresent([SleepStart].self, forKey: .sleeps) ?? []
    deleted = try from.decodeIfPresent([Night].self, forKey: .deleted) ?? []
    ended = try from.decodeIfPresent(Ended.self, forKey: .ended)
    kept = try from.decodeIfPresent([Habit].self, forKey: .kept)
    until = try from.decodeIfPresent(UntilClear.self, forKey: .until)
  }

  /// Which day this is, from 0. Nil outside the test.
  func index(of day: Night, in calendar: Calendar) -> Int? {
    if until != nil { return counted(in: calendar).firstIndex(of: day) }
    return order.indices.first { starts.adding($0, in: calendar) == day }
  }

  public func last(in calendar: Calendar) -> Night {
    if let until { return until.over ?? counted(in: calendar).last ?? starts }
    return starts.adding(max(0, order.count - 1), in: calendar)
  }

  public func side(on day: Night, in calendar: Calendar) -> Side? {
    guard !leftOut.contains(day) else { return nil }
    return index(of: day, in: calendar).map { order[$0] }
  }

  /// What to do that day. Nil on an ordinary day.
  public func change(on day: Night, in calendar: Calendar) -> Change? {
    side(on: day, in: calendar).flatMap { $0 == .first ? pair.first : pair.second }
  }

  /// "Day 6 of 10". Days left out aren't counted, so it's still 10.
  public func count(on day: Night, in calendar: Calendar) -> (day: Int, of: Int)? {
    if until != nil { return index(of: day, in: calendar).map { ($0 + 1, order.count) } }
    guard let index = index(of: day, in: calendar) else { return nil }
    let out = leftOut.count { $0 <= day }
    return (max(1, index + 1 - out), order.count - leftOut.count)
  }

  // MARK: What happens to it

  public var isOver: Bool { ended != nil || kept != nil || until?.withdrawn == true }

  /// Nothing more is read or changed: it's over, or it has its answer.
  var isDone: Bool { isOver || until?.verdict != nil }

  mutating func leaveOut(_ day: Night, in calendar: Calendar) {
    guard !isDone, let side = side(on: day, in: calendar) else { return }
    leftOut.append(day)
    guard until == nil else { return }
    if order.count < Numbers.mostDays { order.append(side) }
  }

  /// Nil for every night. An answer that came from one of them goes too.
  mutating func delete(_ night: Night?, in calendar: Calendar) {
    let gone = sleeps.filter { night == nil || $0.night == night }.map(\.night)
    for one in night.map({ [$0] }) ?? gone where !deleted.contains(one) {
      deleted.append(one)
    }
    if var state = until, let verdict = state.verdict {
      let used = counted(in: calendar).prefix(verdict.days)
      if gone.contains(where: used.contains) {
        state.verdict = nil
        state.withdrawn = true
        until = state
      }
    }
    sleeps.removeAll { night == nil || $0.night == night }
  }

  mutating func end(_ why: Ended) {
    guard !isOver else { return }
    ended = why
  }

  mutating func keep(_ habits: [Habit]) {
    let offered = pair.changes.map(\.habit)
    kept = offered.filter(habits.contains)
  }

  /// Only its own nights, and a later reading of the same night replaces the earlier one. A night
  /// that's no longer read stays: the phone tells only the last 14.
  mutating func read(_ starts: [SleepStart], in calendar: Calendar) {
    guard !isDone else { return }
    var known = Dictionary(sleeps.map { ($0.night, $0) }, uniquingKeysWith: { $1 })
    let deleted = Set(self.deleted)
    let days = until == nil ? nil : Set(counted(in: calendar))
    for start in starts
    where days?.contains(start.night) ?? (side(on: start.night, in: calendar) != nil)
      && !deleted.contains(start.night)
    {
      known[start.night] = start
    }
    sleeps = known.values.sorted { $0.night < $1.night }
  }
}
