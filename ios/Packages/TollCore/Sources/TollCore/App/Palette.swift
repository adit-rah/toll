import Foundation

/// Which of the app's palettes its screens draw in (D166). Night runs from the night's lock
/// starting to its end, the buffers either side of sleep included: the same hours `Selling` keeps
/// the price out of, a lock held from another time zone's hours too (D148). It holds whatever the
/// phone's or Dusk's appearance, and whether Dusk is on or off, since the room is dark either way.
/// The rest of the time the screens draw in the person's Light or Dark.
public enum Palette: Sendable, Equatable {
  case day, night

  public static func at(_ state: DuskState, now: Date, calendar: Calendar) -> Palette {
    guard let sleep = state.lockSleep else { return .day }
    if state.runtime.active[sleep.id] != nil { return .night }
    return sleep.schedule.occurrence(containing: now, calendar: calendar) == nil ? .day : .night
  }

  /// The block screen draws Night's words at any hour: iOS shows it mostly at night, over its own
  /// dark page, and its extension has milliseconds to draw (D127).
  public static let blockScreen = Palette.night
}
