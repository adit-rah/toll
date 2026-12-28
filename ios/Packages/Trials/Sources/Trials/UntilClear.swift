import Foundation
import Promises

/// The answer of a test that ran until it was clear. Once it's given it stays as it is, unless the
/// nights it came from are deleted.
public struct Verdict: Codable, Sendable, Equatable {
  public enum Kind: String, Codable, Sendable {
    case helped, later, noBigDifference, noClearAnswer
  }

  public let kind: Kind
  /// The look that gave it.
  public let days: Int
  /// Sooner for `helped`, later for `later`. For `noBigDifference` the range is in minutes sooner,
  /// and can be on both sides of nought.
  public let minutes: Int
  public let low: Int
  public let high: Int

  public init(_ kind: Kind, days: Int, minutes: Int = 0, low: Int = 0, high: Int = 0) {
    self.kind = kind
    self.days = days
    self.minutes = minutes
    self.low = low
    self.high = high
  }
}

/// What a test that runs until its answer is clear keeps beside its days. A 10-day test has none.
public struct UntilClear: Codable, Sendable, Equatable {
  /// The last day it looked, so each look happens once and nights that come late can't add one.
  public internal(set) var looked = 0
  public internal(set) var verdict: Verdict?
  /// The day it stopped, by an answer or by hand.
  public internal(set) var over: Night?
  /// The day three weeks with no counted night were first seen at the end. The phone may not have
  /// read its tracker yet, so it takes another day to believe it.
  var quietSeen: Night?
  /// The morning a look began to wait for last night.
  var waited: Night?
  /// The first day of a break that was still on at the last look.
  var pausedSince: Night?
  /// The answer went with its nights. No other is worked out in its place.
  public internal(set) var withdrawn = false

  init() {}

  public init(from decoder: any Decoder) throws {
    let from = try decoder.container(keyedBy: CodingKeys.self)
    looked = try from.decodeIfPresent(Int.self, forKey: .looked) ?? 0
    verdict = try from.decodeIfPresent(Verdict.self, forKey: .verdict)
    over = try from.decodeIfPresent(Night.self, forKey: .over)
    pausedSince = try from.decodeIfPresent(Night.self, forKey: .pausedSince)
    quietSeen = try from.decodeIfPresent(Night.self, forKey: .quietSeen)
    waited = try from.decodeIfPresent(Night.self, forKey: .waited)
    withdrawn = try from.decodeIfPresent(Bool.self, forKey: .withdrawn) ?? false
  }
}

extension Trial {
  /// One change against ordinary days, mixed in blocks: half of each block has the change.
  public init(
    untilClear change: Change, starts: Night, using dice: inout some RandomNumberGenerator
  ) {
    var days: [Side] = []
    while days.count < Numbers.clearDays {
      var block: [Side] =
        Array(repeating: .first, count: Numbers.block / 2)
        + Array(repeating: .second, count: Numbers.block / 2)
      for left in block.indices.dropFirst().reversed() {
        block.swapAt(left, Int(dice.next(upperBound: UInt64(left + 1))))
      }
      days += block
    }
    self.init(
      Pair(change, nil), starts: starts, order: Array(days.prefix(Numbers.clearDays)),
      until: UntilClear())
  }

  /// The last day by the calendar, whatever is missing.
  func lastDay(in calendar: Calendar) -> Night {
    starts.adding(Numbers.longestDays - 1, in: calendar)
  }

  /// The days that count, in order. A day of a break isn't one, so the order waits for them.
  func counted(in calendar: Calendar) -> [Night] {
    let out = Set(leftOut)
    var days: [Night] = []
    var day = starts
    let last = lastDay(in: calendar)
    while days.count < order.count, day <= last {
      if !out.contains(day) { days.append(day) }
      day = day.adding(1, in: calendar)
    }
    return days
  }

  /// The nights as the rule takes them.
  public func samples(in calendar: Calendar) -> [ClearRule.Sample] {
    let days = Dictionary(
      counted(in: calendar).enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
    return sleeps.compactMap { sleep in
      days[sleep.night].map { day in
        ClearRule.Sample(
          day: day, on: order[day] == .first,
          weekend: Numbers.weekend.contains(sleep.night.weekday(in: calendar)),
          asleep: Double(sleep.time.minutesAfterNoon))
      }
    }
  }

  /// Breaks first, then the nights, then any look that's due.
  mutating func look(at now: Around) {
    undoAnEndStillAhead(now)
    guard var state = until, !isDone else { return }
    let calendar = now.calendar
    if now.takesABreak {
      let since = state.pausedSince ?? now.today
      leaveOutBreak(from: since, through: now.today, in: calendar)
      state.pausedSince = since
    } else if let since = state.pausedSince {
      leaveOutBreak(from: since, through: now.today.adding(-1, in: calendar), in: calendar)
      state.pausedSince = nil
    }
    until = state
    read(now.sleeps ?? [], in: calendar)
    if isReadyToJudge(now) { judge(now, stop: stop(now)) }
    if until?.verdict == nil, now.endsUntilClear {
      end(.somethingChanged)
      until?.over = now.today
    }
  }

  /// An end that lies after today came from a clock that was set ahead. With the clock back, the
  /// test goes on from the looks that have really passed.
  private mutating func undoAnEndStillAhead(_ now: Around) {
    guard var state = until, state.verdict?.kind == .noClearAnswer,
      let over = state.over, over > now.today
    else { return }
    (state.verdict, state.over, state.quietSeen) = (nil, nil, nil)
    let passed = counted(in: now.calendar).count { $0 < now.today }
    state.looked = min(state.looked, passed / Numbers.lookEvery * Numbers.lookEvery)
    until = state
  }

  /// Last night's sleep may still be on its way from the watch, and with it others that haven't been
  /// read. So a look waits for it, or for noon. Someone who only opens the app before noon is waited
  /// for one morning, and judged the next.
  private mutating func isReadyToJudge(_ now: Around) -> Bool {
    let lastNight = now.today.adding(-1, in: now.calendar)
    let noon = now.today.date(at: Numbers.noon, in: now.calendar)
    if now.sleeps?.contains(where: { $0.night == lastNight }) == true
      || noon.map({ now.now >= $0 }) == true
    {
      until?.waited = nil
      return true
    }
    if until?.waited == lastNight { return true }
    until?.waited = now.today
    return false
  }

  private mutating func leaveOutBreak(from: Night, through: Night, in calendar: Calendar) {
    var day = max(from, starts)
    let end = min(through, lastDay(in: calendar))
    while day <= end {
      if !leftOut.contains(day) { leftOut.append(day) }
      day = day.adding(1, in: calendar)
    }
  }

  /// The night it has to end on, answer or not: the last by the calendar, or the one that made
  /// three weeks in a row with no counted night. A night they deleted isn't missing.
  private mutating func stop(_ now: Around) -> Night? {
    let calendar = now.calendar
    let there = Set(sleeps.map(\.night)).union(deleted)
    let out = Set(leftOut)
    let last = lastDay(in: calendar)
    var (day, quiet, full) = (starts, 0, Night?.none)
    // Yesterday's night may still be on its way.
    while day <= last, day < now.today.adding(-1, in: calendar) {
      // A day of a break is neither a night nor a missing one.
      if out.contains(day) {
      } else if there.contains(day) {
        // Nights after the hole were read, so those in it never will be.
        if let full { return full }
        quiet = 0
      } else {
        quiet += 1
        if quiet == Numbers.quietDays { full = day }
      }
      day = day.adding(1, in: calendar)
    }
    if let full {
      let seen = until?.quietSeen ?? now.today
      until?.quietSeen = seen
      if seen < now.today { return full }
    } else {
      until?.quietSeen = nil
    }
    return now.today > last ? last : nil
  }

  private mutating func judge(_ now: Around, stop: Night?) {
    guard var state = until else { return }
    // Looks that were due before it stopped are still taken, whatever their life is like now.
    guard stop != nil || !(now.takesABreak || now.endsUntilClear) else { return }
    let days = counted(in: now.calendar)
    let samples = samples(in: now.calendar)
    var due = max(Numbers.firstLook, state.looked + Numbers.lookEvery)
    while due <= days.count, state.verdict == nil, stop.map({ days[due - 1] <= $0 }) != false {
      let night = days[due - 1]
      guard night < now.today else { break }
      state.looked = due
      state.verdict = ClearRule.look(
        samples, days: due, on: order.prefix(due).count { $0 == .first })
      if state.verdict == nil, due == days.count {
        state.verdict = Verdict(.noClearAnswer, days: due)
      }
      if state.verdict != nil { state.over = night }
      due += Numbers.lookEvery
    }
    if let stop, state.verdict == nil {
      state.verdict = Verdict(.noClearAnswer, days: days.count { $0 <= stop })
      state.over = stop
    }
    until = state
  }
}

extension Around {
  /// These nights aren't counted, and a test that runs until it's clear carries on afterwards.
  var takesABreak: Bool { paused || !situation.isDisjoint(with: Self.breaks) }

  /// The rest of what turns tests off ends this kind too.
  var endsUntilClear: Bool {
    health == .careful || !situation.isDisjoint(with: Self.noTests.subtracting(Self.breaks))
  }

  static let breaks: Situation = [.ill, .away, .hardTime, .ramadan, .somethingBig]
}
