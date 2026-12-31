import Foundation
import Promises

/// The night a widget's picture is drawn for, by the rule Tonight's own page follows, so the two show
/// one moment alike.
enum WidgetSky {
  static func night(
    _ status: LockStatus?, _ inputs: WidgetInputs, at now: Date, in calendar: Calendar
  ) -> Span? {
    guard let status else { return nil }
    // For a while after the unlock it's still the night that ended: its light is coming up.
    let ended = inputs.plannedSpan(at: now, in: calendar).flatMap {
      $0.unlock <= now && now < $0.unlock.addingTimeInterval(Numbers.lightUp) ? $0 : nil
    }
    if let ended { return ended }
    // A daytime lock by itself isn't a night, and with nothing to lock no light hangs in the sky.
    let usual = inputs.day(at: now, in: calendar)?.usual
    if status.isOnlyDaytime(usual: usual, at: now, in: calendar) { return nil }
    switch status.state {
    case .notSetUp, .broken, .skipped, .paused, .away: return nil
    case .open, .due, .locked, .overdue, .waiting, .unlocked: return status.span
    }
  }
}
