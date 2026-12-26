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

  /// With no answer the lock reads as open with nothing set, and only what the rule lets through
  /// without one is shown.
  func snapshot(at now: Date, in calendar: Calendar) -> Snapshot {
    let lock =
      status(at: now, in: calendar)
      ?? LockStatus(.open, span: nil, apps: 0, unlocksLeft: nil, version: 0)
    let night = Night(containing: now, in: calendar)
    let held = day(at: now, in: calendar)
    let plan = DayPlan(held, calendar: calendar)
    return Snapshot(
      now: now, calendar: calendar, lock: lock, usual: held?.usual, tonight: plan.tonight(night),
      offer: plan.offer(at: now), facts: plan.facts(at: now), window: held?.window ?? .rooftops,
      sky: held?.sky ?? .nowhere)
  }
}

extension SkyPlace {
  /// With no day nothing but the window is drawn, so any place will do.
  public static let nowhere = SkyPlace(
    city: "", latitude: 45, longitude: 0, timeZone: "", snowyWinters: false)
}
