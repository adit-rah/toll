import Foundation
import Promises

/// What the widget can get at without the app: what the lock and the app left for it.
public struct WidgetInputs: Sendable {
  public var answer: WidgetAnswer?
  public var day: WidgetDay?

  public init(answer: WidgetAnswer?, day: WidgetDay?) {
    self.answer = answer
    self.day = day
  }

  public func day(at now: Date, in calendar: Calendar) -> WidgetDay? {
    day.flatMap { $0.holds(at: now, in: calendar) ? $0 : nil }
  }

  /// The lock's answer, if it can still be believed at this moment.
  public func status(at now: Date, in calendar: Calendar) -> LockStatus? {
    guard let answer, answer.form == WidgetAnswer.form, answer.from <= now, now < answer.trueUntil,
      answer.zone == calendar.timeZone.identifier
    else { return nil }
    return answer.status
  }

  /// The hours of a lock whose time has just come, when nothing that holds says anything of it: the
  /// last answer ran out at that moment, or there's none yet. They're hours and no more, never that
  /// anything is locked.
  func hoursBridged(at now: Date, in calendar: Calendar) -> Span? {
    guard status(at: now, in: calendar) == nil else { return nil }
    let span: Span?
    if let answer {
      guard answer.form == WidgetAnswer.form, answer.from <= now,
        answer.zone == calendar.timeZone.identifier,
        [.open, .due].contains(answer.status.state)
      else { return nil }
      span = answer.status.span
    } else {
      span = plannedSpan(at: now, in: calendar)
    }
    return span.flatMap {
      $0.lock <= now && now < $0.lock.addingTimeInterval(Numbers.bridge) ? $0 : nil
    }
  }

  /// The night whose unlock has just been, while its light is still coming up: from what the lock
  /// wrote down of it, never worked out from the usual times.
  func justEnded(at now: Date) -> Span? {
    answer?.lastNight.flatMap {
      $0.unlock <= now && now < $0.unlock.addingTimeInterval(Numbers.lightUp) ? $0 : nil
    }
  }

  private func plannedSpan(at now: Date, in calendar: Calendar) -> Span? {
    // Just past the lock time it's still the night whose lock that is, or the one before.
    let night = Night(containing: now.addingTimeInterval(-Numbers.bridge), in: calendar)
    let lines = DayPlan(day(at: now, in: calendar), calendar: calendar).tonight(night)?.lines
    guard let lock = lines?.first(where: { $0.line.kind == .lock })?.at,
      let unlock = lines?.first(where: { $0.line.kind == .unlock })?.at, lock < unlock
    else { return nil }
    return Span(lock: lock, unlock: unlock)
  }

  /// With no answer the lock reads as open with nothing set, and only what the rule lets through
  /// without one is shown.
  func snapshot(at now: Date, in calendar: Calendar, size: WidgetSize) -> Snapshot {
    let lock =
      status(at: now, in: calendar)
      ?? LockStatus(.open, span: nil, apps: 0, unlocksLeft: nil, version: 0)
    let night = Night(containing: now, in: calendar)
    let held = day(at: now, in: calendar)
    let plan = DayPlan(held, calendar: calendar, size: size)
    return Snapshot(
      now: now, calendar: calendar, lock: lock, usual: held?.usual, tonight: plan.tonight(night),
      offer: plan.offer(at: now), facts: plan.facts(at: now), window: held?.window ?? .rooftops,
      sky: held?.sky ?? SkyPlace(of: calendar.timeZone))
  }
}
