import Foundation
import Promises
import Synchronization

/// A lock that keeps its word and touches nothing. It knows the usual hours, lock now, undo, skip, the
/// two unlocks and a pause: enough to build a page against, and no more than that.
public final class StandInLock: LockPart {
  private struct Kept {
    var hours: UsualHours
    var rules = NightRules()
    var daytime: [DaytimeLock] = []
    var records: [NightRecord]
    var state: LockState?
    var tonight: (night: Night, span: Span?)?
  }
  private let kept: Mutex<Kept>
  private let calendar: Calendar
  private let apps: Int

  public init(_ person: Person, apps: Int = 6, nights: [NightRecord] = []) {
    let lock = person.asleep.adding(-30).rounded(to: 10)
    let week = UsualHours.Hours(lock: lock, unlock: person.awake)
    let weekend = UsualHours.Hours(
      lock: lock.adding(person.weekendLater), unlock: person.awake.adding(person.weekendLater))
    kept = Mutex(Kept(hours: .init(weeknights: week, weekend: weekend), records: nights))
    calendar = person.calendar
    self.apps = apps
  }

  public func usual() -> UsualHours? { kept.withLock { $0.hours } }
  public func rules() -> NightRules { kept.withLock { $0.rules } }
  public func daytime() -> [DaytimeLock] { kept.withLock { $0.daytime } }
  public func nights() -> [NightRecord] { kept.withLock { $0.records } }

  /// Shows a page in a state a real lock reaches on its own.
  public func pretend(_ state: LockState?) { kept.withLock { $0.state = state } }

  public func status(at now: Date) -> LockStatus { kept.withLock { status($0, at: now) } }

  public func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    kept.withLock { kept in
      let night = Night(containing: now, in: calendar)
      let before = status(kept, at: now)
      switch command {
      case .lockNow:
        guard !before.isLocked else { return .refused(.alreadyLocked, before) }
        guard let span = before.span, span.lock.timeIntervalSince(now) <= 6 * 3600 else {
          return .refused(.tooEarly, before)
        }
        kept.tonight = (night, Span(lock: now, unlock: span.unlock))
        kept.state = .locked(.init(since: now, early: true, undoUntil: now.addingTimeInterval(10)))
      case .undo, .useUsualTonight, .resume, .keepLocked, .lockAgain, .imUp:
        kept.tonight = nil
        kept.state = nil
      case .lockLater(let date), .turnIn(let date):
        guard let span = before.span else { return .refused(.notSetUp, before) }
        kept.tonight = (night, Span(lock: date, unlock: span.unlock))
      case .tonight(let span): kept.tonight = (night, span)
      case .skipTonight: kept.state = .skipped
      case .unlock(let kind):
        kept.state = .unlocked(kind, locksAgain: now.addingTimeInterval(300))
      case .pause(let why, let until): kept.state = .paused(why, until: until)
      case .setUsual(let hours): kept.hours = hours
      case .setRules(let rules): kept.rules = rules
      case .saveDaytime(let lock):
        kept.daytime.removeAll { $0.id == lock.id }
        kept.daytime.append(lock)
      case .deleteDaytime(let id): kept.daytime.removeAll { $0.id == id }
      case .skipDaytimeToday: break
      case .deleteEverything: kept.records = []
      }
      return .done(status(kept, at: now))
    }
  }

  private func status(_ kept: Kept, at now: Date) -> LockStatus {
    let night = Night(containing: now, in: calendar)
    let changed = kept.tonight.flatMap { $0.night == night ? $0.span : nil }
    let span = changed ?? usualSpan(night, kept.hours)
    let usual: LockState =
      span.map { $0.contains(now) } == true ? .locked(.init(since: span?.lock ?? now)) : .open
    return LockStatus(
      kept.state ?? usual, span: span, apps: apps, unlocksLeft: kept.rules.unlocksAWeek, version: 0)
  }

  private func usualSpan(_ night: Night, _ hours: UsualHours) -> Span? {
    guard let hours = hours.byWeekday[night.weekday(in: calendar)],
      let lock = night.date(at: hours.lock, in: calendar),
      let unlock = night.date(at: hours.unlock, in: calendar)
    else { return nil }
    return Span(lock: lock, unlock: unlock > lock ? unlock : unlock.addingTimeInterval(86_400))
  }
}

/// A plan that never changes: the lock, and the lines this person would get, by the simple rules.
public struct StandInPlan: PlanPart {
  public let person: Person
  public var waiting: PlanOffer?

  public init(_ person: Person, offer: PlanOffer? = nil) {
    self.person = person
    waiting = offer
  }

  public func plan(at now: Date) -> Plan? {
    let lock = person.asleep.adding(-30).rounded(to: 10)
    var lines = [PlanLine(.lock, at: lock, reason: .beforeSleep(minutes: 30))]
    if !person.situation.contains(.justTheLock) {
      lines.append(
        .init(.goOutside, at: person.awake.adding(30), reason: .afterWaking(minutes: 30)))
      lines.append(.init(.dimLights, at: lock.adding(-30), reason: .beforeLock(minutes: 30)))
      if person.drinksCoffeeLate {
        lines.append(.init(.lastCoffee, at: lock.adding(-500), reason: .beforeLock(minutes: 500)))
      }
      if person.keepsUp.contains(.onlyFreeTime) {
        let from = lock.adding(-100)
        lines.append(
          .init(.freeTime, at: from, ends: from.adding(60), reason: .beforeLock(minutes: 40)))
      }
      if person.keepsUp.contains(.cantStopThinking) {
        lines.append(.init(.tomorrowsTasks, at: lock.adding(-20), reason: .beforeLock(minutes: 20)))
      }
      if person.keepsUp.contains(.losesTrack) {
        lines.append(.init(.reminder, at: lock.adding(-10), reason: .beforeLock(minutes: 10)))
      }
    }
    lines.append(.init(.unlock, at: person.awake, reason: .usualWaking))
    // From waking: the morning first, then the evening, past midnight last.
    let wake = person.awake.minutes
    let sorted = lines.sorted {
      (($0.time?.minutes ?? 0) - wake + 1440) % 1440 < (($1.time?.minutes ?? 0) - wake + 1440)
        % 1440
    }
    return Plan(lines: sorted, from: person.from)
  }

  public func tonight(_ night: Night) -> Tonight? {
    let calendar = person.calendar
    let moments = (plan(at: .distantPast)?.lines ?? []).compactMap { line -> Tonight.Moment? in
      guard let time = line.time, let at = night.date(at: time, in: calendar) else { return nil }
      return .init(line, at: at, ends: line.ends.flatMap { night.date(at: $0, in: calendar) })
    }
    return Tonight(night: night, lines: moments.sorted { $0.at < $1.at })
  }

  public func offer(at now: Date) -> PlanOffer? { waiting.flatMap { $0.ends > now ? $0 : nil } }
  public func holdingStill(at now: Date) -> HoldingStill? {
    waiting == nil ? .nothingToChange : nil
  }
  public func situation(at now: Date) -> Situation { person.situation }
  public func history() -> [PlanEvent] { [] }
  public func send(_ command: PlanCommand, at now: Date) async -> PlanAnswer { .done }
}
