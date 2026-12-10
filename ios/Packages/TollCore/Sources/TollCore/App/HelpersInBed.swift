import Foundation

extension HomeSnapshot {
  /// Between the lock and bed (D76), while the night is locked and not paused: the minutes left
  /// until bed, rounded up. Nil once bed has come, during a pause, or with the helpers off (D80).
  static func untilBed(_ state: DuskState, hero: Hero, now: Date, calendar: Calendar) -> Int? {
    guard state.helpers.on, case .blocked = hero, let sleep = state.sleepBlock,
      let end = state.runtime.active[sleep.id],
      let bed = sleep.schedule.nextStart(after: now, calendar: calendar), bed < end
    else { return nil }
    return max(1, Int((bed.timeIntervalSince(now) / 60).rounded(.up)))
  }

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
