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
  /// The first day of a break that was still on at the last look.
  var pausedSince: Night?
  /// Nights they deleted, which are never read again.
  var deleted: [Night] = []
  /// The answer went with its nights. No other is worked out in its place.
  public internal(set) var withdrawn = false

  init() {}

  public init(from decoder: any Decoder) throws {
    let from = try decoder.container(keyedBy: CodingKeys.self)
    looked = try from.decodeIfPresent(Int.self, forKey: .looked) ?? 0
    verdict = try from.decodeIfPresent(Verdict.self, forKey: .verdict)
    over = try from.decodeIfPresent(Night.self, forKey: .over)
    pausedSince = try from.decodeIfPresent(Night.self, forKey: .pausedSince)
    deleted = try from.decodeIfPresent([Night].self, forKey: .deleted) ?? []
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

  /// The days that count, in order. A day of a break isn't one, so the order waits for them.
  func counted(in calendar: Calendar) -> [Night] {
    let out = Set(leftOut)
    var days: [Night] = []
    var day = starts
    while days.count < order.count {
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
    judge(now)
    if until?.verdict == nil, now.endsUntilClear {
      end(.somethingChanged)
      until?.over = now.today
    }
  }

  private mutating func leaveOutBreak(from: Night, through: Night, in calendar: Calendar) {
    var day = max(from, starts)
    while day <= through {
      if !leftOut.contains(day) { leftOut.append(day) }
      day = day.adding(1, in: calendar)
    }
  }

  private mutating func judge(_ now: Around) {
    guard var state = until, !now.takesABreak, !now.endsUntilClear else { return }
    let days = counted(in: now.calendar)
    let samples = samples(in: now.calendar)
    var due = max(Numbers.firstLook, state.looked + Numbers.lookEvery)
    while due <= days.count, state.verdict == nil {
      let night = days[due - 1]
      // The last night may still be on its way from the watch, for a day.
      let isIn = night < now.today && sleeps.contains { $0.night == night }
      guard isIn || night < now.today.adding(-1, in: now.calendar) else { break }
      state.looked = due
      state.verdict = ClearRule.look(samples, days: due)
      if state.verdict == nil, due == days.count {
        state.verdict = Verdict(.noClearAnswer, days: due)
      }
      if state.verdict != nil { state.over = night }
      due += Numbers.lookEvery
    }
    until = state
  }

  /// Nil for every night. An answer that came from one of them goes too.
  mutating func delete(_ night: Night?, in calendar: Calendar) {
    guard var state = until else { return }
    let gone = sleeps.filter { night == nil || $0.night == night }
    if let night, !state.deleted.contains(night) { state.deleted.append(night) }
    if let verdict = state.verdict {
      let used = counted(in: calendar).prefix(verdict.days)
      if gone.contains(where: { used.contains($0.night) }) {
        state.verdict = nil
        state.withdrawn = true
      }
    }
    until = state
    sleeps.removeAll { night == nil || $0.night == night }
  }
}

extension Around {
  /// These nights aren't counted, and a test that runs until it's clear carries on afterwards.
  var takesABreak: Bool { paused || !situation.isDisjoint(with: Self.breaks) }

  /// The rest of what turns tests off ends this kind too.
  var endsUntilClear: Bool {
    health == .careful || !situation.isDisjoint(with: Self.noTests.subtracting(Self.breaks))
  }

  static let breaks: Situation = [.ill, .away, .hardTime, .ramadan]
}
