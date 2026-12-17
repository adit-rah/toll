import Foundation

/// Which of the app's palettes its screens draw in (D166). Night runs through the night's lock
/// hours, from its start to its end with the buffers either side of sleep included (the same
/// hours `Selling` uses for the night), and through a lock held from another time zone's hours
/// (D148). It holds whatever the phone's or Dusk's appearance, and whether Dusk is on or off,
/// since the room is dark either way. The rest of the time the screens draw in the person's Light
/// or Dark. The block screen is always Night (`ShieldIcon`, D166).
public enum Palette: Sendable, Equatable {
  case day, night

  public static func at(_ state: DuskState, now: Date, calendar: Calendar) -> Palette {
    guard let sleep = state.lockSleep else { return .day }
    if state.runtime.active[sleep.id] != nil { return .night }
    return sleep.schedule.occurrence(containing: now, calendar: calendar) == nil ? .day : .night
  }
}
