import Foundation
import Promises

extension WindowEngine {
  /// The same facts moved to an hour of this evening or the morning after it, for a page that shows
  /// a window at a time of day. With no lock coming, the usual times stand in, so there's a light.
  public func facts(_ facts: WindowFacts, showing window: WindowID, at time: TimeOfDay)
    -> WindowFacts
  {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: facts.sky.timeZone) ?? .gmt
    let night = Night(containing: facts.now, in: calendar)
    var moved = facts
    moved.window = window
    moved.now = night.date(at: time, in: calendar) ?? facts.now
    moved.span =
      facts.span
      ?? night.span(lock: Tuning.usualLock, unlock: Tuning.usualUnlock, in: calendar)
    return moved
  }
}
