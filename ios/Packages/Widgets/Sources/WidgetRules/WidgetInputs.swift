import Foundation
import Promises

/// What the widget can get at without the app: what the lock and the app left for it, the lock's
/// usual times as backed up and the person's window.
public struct WidgetInputs: Sendable {
  public var answer: WidgetAnswer?
  public var day: WidgetDay?
  public var usual: UsualHours?
  public var window: WindowID
  public var sky: SkyPlace

  public init(
    answer: WidgetAnswer?, day: WidgetDay? = nil, usual: UsualHours? = nil,
    window: WindowID = .rooftops, sky: SkyPlace
  ) {
    self.answer = answer
    self.day = day
    self.usual = usual
    self.window = window
    self.sky = sky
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
    let plan = DayPlan(day(at: now, in: calendar), calendar: calendar)
    return Snapshot(
      now: now, calendar: calendar, lock: lock, usual: usual, tonight: plan.tonight(night),
      offer: plan.offer(at: now), facts: plan.facts(at: now), window: window, sky: sky)
  }
}
