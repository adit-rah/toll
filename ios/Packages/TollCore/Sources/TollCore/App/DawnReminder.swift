import Foundation

/// Dawn's reminder at bed (D123, amending D68): a second notification, switched on by the person,
/// at the night's stored start, bed, which is the lock plus the gap. Tapping it opens the start
/// sheet. Planned with the heads-up and handed to iOS beside it, under its own identifier.
public struct DawnReminder: Hashable, Sendable {
  /// Pending notifications are named with this and the time in seconds since 1970.
  public static let prefix = "dawn-"

  public var at: Date
  public var title: String
  public var body: String

  public var identifier: String { Self.prefix + String(Int(at.timeIntervalSince1970)) }

  /// The next `nightsAhead` nights' reminders still to come, oldest first: none unless Dawn and
  /// its reminder are on, the phone's black is dark, and iOS allows notifications; none for a
  /// night after the free nights unless bought (P-2), since Dawn needs them like the rest, and none
  /// for a night that starts while Dusk is turned off (D141).
  public static func schedule(
    _ state: DuskState, oled: Bool, permission: NotificationPermission, now: Date,
    calendar: Calendar, config: TollConfig = .defaults
  ) -> [DawnReminder] {
    guard state.dawn.on, state.dawn.reminder, oled, permission == .allowed,
      state.setupFinishedAt != nil, let tonight = state.sleepBlock
    else { return [] }
    let tonightEnds = state.runtime.active[tonight.id]
    var result: [DawnReminder] = []
    // In the gap the night is already on, and its bed still to come on its own hours: a plan made
    // then keeps tonight's reminder (D132).
    if let tonightEnds, let bed = tonight.schedule.nextStart(after: now, calendar: calendar),
      bed < tonightEnds
    {
      result.append(reminder(bed, calendar))
    }
    // A held edit (B-3) applies when tonight's night ends, so every bed after it uses its hours.
    var sleep = tonight
    if case .save(let draft) = state.pending[sleep.id] { sleep = draft }
    guard sleep.isOn else { return result }
    let lock = sleep.schedule.locking(before: state.gap.upcoming, after: state.after.upcoming)
    var cursor = max(now, tonightEnds ?? now)
    var skipped = 0
    while result.count < config.headsUp.nightsAhead, skipped <= 2 * config.off.weekNights {
      guard let bed = sleep.schedule.nextStart(after: cursor, calendar: calendar) else { break }
      cursor = bed
      if state.offs.covers(bed) {
        skipped += 1
        continue
      }
      guard
        HeadsUp.entitled(
          state.trial, at: bed, schedule: lock, calendar: calendar, config: config,
          off: state.offs)
      else { break }
      result.append(reminder(bed, calendar))
    }
    return result
  }

  static func reminder(_ bed: Date, _ calendar: Calendar) -> DawnReminder {
    DawnReminder(
      at: bed, title: Copy.Dawn.reminderTitle(Copy.time(bed, in: calendar)),
      body: Copy.Dawn.reminderBody)
  }
}
