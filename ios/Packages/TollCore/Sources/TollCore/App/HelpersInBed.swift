import Foundation

extension HomeSnapshot {
  /// Someone lying awake can open Before bed's helpers (D138): from bed until wake, while the
  /// night's block is locked and not paused, with the helpers on. The buffer after waking isn't the
  /// night any more, and during a pause the phone is already in hand. Opening one only writes a
  /// log line, so nothing it does opens a locked app.
  static func helpersInBed(_ state: DuskState, hero: Hero, now: Date, calendar: Calendar) -> Bool {
    guard state.helpers.on, case .blocked = hero, let sleep = state.sleepBlock,
      state.runtime.active[sleep.id] != nil
    else { return false }
    return sleep.schedule.occurrence(containing: now, calendar: calendar) != nil
  }
}
