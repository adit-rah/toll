import Foundation
import Promises

/// What a page can ask for.
public enum TrialCommand: Codable, Sendable, Equatable {
  public static let part = "trials"

  case start(Pair)
  /// One change against ordinary days, until the answer is clear.
  case startUntilClear(Change)
  /// "Leave today out of the test".
  case leaveTodayOut
  case end
  case keep([Habit])
  /// "Not now", on the invitation.
  case notNow
  /// Every one of them, with the nights in them. It counts as "Not now", so that deleting brings no
  /// invitation.
  case forget
}

/// Every test someone has done, oldest first, and the one that's on. One at a time.
public struct Trials: Codable, Sendable, Equatable {
  public private(set) var all: [Trial] = []
  /// The last day they said "Not now".
  public private(set) var refused: Night?

  public init() {}

  public init(from decoder: any Decoder) throws {
    let from = try decoder.container(keyedBy: CodingKeys.self)
    all = try from.decode([Trial].self, forKey: .all)
    refused = try from.decodeIfPresent(Night.self, forKey: .refused)
  }

  public mutating func carryOut(
    _ command: TrialCommand, _ now: Around, using dice: inout some RandomNumberGenerator
  ) {
    switch command {
    case .start(let pair):
      guard now.mayTest, running(now) == nil else { return }
      all.append(Trial(pair, starts: now.firstDay, using: &dice))
    case .startUntilClear(let change):
      guard now.mayTest, running(now) == nil else { return }
      all.append(Trial(untilClear: change, starts: now.firstDay, using: &dice))
    case .leaveTodayOut:
      change { $0.leaveOut(now.today, in: now.calendar) }
    case .end:
      guard running(now) != nil else { return }
      change { $0.end(.byThem) }
      // One that hadn't started has nothing to keep.
      if let last = all.last, last.ended != nil, now.today < last.starts {
        all.removeLast()
      } else {
        change { $0.until?.over = now.today }
      }
    case .keep(let habits):
      guard latest(now) == .ready else { return }
      change { $0.keep(habits) }
    case .notNow: refused = now.today
    case .forget:
      all = []
      refused = now.today
    }
  }

  private mutating func change(_ what: (inout Trial) -> Void) {
    guard !all.isEmpty else { return }
    what(&all[all.count - 1])
  }

  /// Whenever the app runs: the nights that are known now, and whether life changed.
  public mutating func look(at now: Around) {
    guard latest(now) != nil else { return }
    if all.last?.until != nil { return change { $0.look(at: now) } }
    change {
      $0.read(now.sleeps ?? [], in: now.calendar)
      // Once the days are over, a trip or a cold takes nothing from the nights that were.
      if now.today <= $0.last(in: now.calendar), now.endsTests { $0.end(.somethingChanged) }
    }
  }

  /// They deleted a night, or all of them with nil. Only a test that runs until it's clear gives an
  /// answer, so only those lose anything.
  public mutating func delete(_ night: Night?, in calendar: Calendar) {
    for index in all.indices { all[index].delete(night, in: calendar) }
  }

  // MARK: What's true now

  public enum Stage: Sendable, Equatable {
    /// Started, and the first day is tomorrow.
    case waiting
    case running
    case ready
    /// The days are over, and too few nights are known to show.
    case tooFew
  }

  /// The newest test, until they've ended it or decided.
  public func latest(_ now: Around) -> Stage? {
    guard let trial = all.last, !trial.isOver else { return nil }
    if now.today < trial.starts { return .waiting }
    if let until = trial.until {
      guard until.verdict != nil else { return .running }
      return Results(trial, in: now.calendar) != nil ? .ready : .tooFew
    }
    if now.today <= trial.last(in: now.calendar) { return .running }
    if Results(trial, in: now.calendar) != nil { return .ready }
    // Last night's sleep may still be on its way from the watch.
    return now.today <= trial.last(in: now.calendar).adding(1, in: now.calendar)
      ? .running : .tooFew
  }

  /// The test that's on, for the plan too, which stands still until it's over.
  public func running(_ now: Around) -> Trial? {
    switch latest(now) {
    case .waiting, .running: all.last
    case .ready, .tooFew, nil: nil
    }
  }

  /// The morning after its last night.
  public func resultsDay(_ now: Around) -> Night? {
    running(now)?.last(in: now.calendar).adding(1, in: now.calendar)
  }

  /// What today asks for, while it can still be done.
  public func today(_ now: Around) -> Change? {
    now.mayTest ? running(now)?.change(on: now.today, in: now.calendar) : nil
  }

  /// The habits being tested that aren't today's. The plan's lines for them stay off today's list.
  public func hiddenToday(_ now: Around) -> [Habit] {
    guard let trial = running(now), latest(now) == .running else { return [] }
    let today = trial.change(on: now.today, in: now.calendar)?.habit
    return trial.pair.changes.map(\.habit).filter { $0 != today }
  }

  /// What the plan is told: that it stands still, every day on which one of its lines isn't the
  /// day's, and the test's own time where it is. All at once, so a day the app isn't opened is right too.
  public func toldToThePlan(_ now: Around) -> [String] {
    guard let trial = running(now) else { return ["off"] }
    // The plan stands still for a 10-day test only.
    var told = [trial.until == nil ? "on" : "open"]
    var day = trial.starts
    while day <= trial.last(in: now.calendar) {
      // A day of a break asks nothing and leaves the plan's lines as they are.
      let isBreak = trial.until != nil && trial.leftOut.contains(day)
      let asked = trial.change(on: day, in: now.calendar)
      for change in trial.pair.changes where !isBreak {
        guard let line = change.habit.line else { continue }
        let one = "\(line.rawValue) \(day.year)-\(day.month)-\(day.day)"
        if change.habit != asked?.habit {
          told.append(one)
        } else if let time = change.time {
          told.append("\(one) \(time.minutes)")
        }
      }
      day = day.adding(1, in: now.calendar)
    }
    return told
  }

  /// Their own rules, from what they kept: the last word on each habit.
  public var rules: [Change] {
    var found: [Change] = []
    var seen: Set<Habit> = []
    for trial in all.reversed() {
      guard let kept = trial.kept else { continue }
      for change in trial.pair.changes where seen.insert(change.habit).inserted {
        if kept.contains(change.habit) { found.append(change) }
      }
    }
    return found
  }

  /// Every habit they've decided about, newest first.
  public var finished: [(change: Change, kept: Bool)] {
    all.reversed().flatMap { trial in
      trial.kept.map { kept in
        trial.pair.changes.map { ($0, kept.contains($0.habit)) }
      } ?? []
    }
  }

  public var tried: Set<Habit> { Set(finished.map(\.change.habit)) }

  /// Whether to invite them, about once a month.
  public func mayInvite(_ now: Around) -> Bool {
    guard now.mayTest, [nil, .tooFew].contains(latest(now)) else { return false }
    guard (now.sleeps?.count ?? 0) >= Numbers.nightsBefore else { return false }
    let last = [refused, all.last.map { $0.last(in: now.calendar) }].compactMap { $0 }.max()
    return last.map { $0.adding(Numbers.nightsBetween, in: now.calendar) <= now.today } ?? true
  }
}
