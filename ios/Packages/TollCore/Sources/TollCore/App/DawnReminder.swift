import Foundation

/// Dawn's reminder (D123, amending D68): a second notification, switched on by the person, when
/// the night's apps are blocked. The night's stored start is when the person falls asleep (D97),
/// too late to be told to plug in, so it comes at the block's start (D127). Tapping it opens the
/// start sheet. Planned with the heads-up and handed to iOS beside it, under its own identifier.
public struct DawnReminder: Hashable, Sendable {
  /// Pending notifications are named with this and the time in seconds since 1970.
  public static let prefix = "dawn-"

  public var at: Date
  public var title: String
  public var body: String

  public var identifier: String { Self.prefix + String(Int(at.timeIntervalSince1970)) }

  /// The next `nightsAhead` nights' reminders still to come, oldest first: none unless Dawn and
  /// its reminder are on, the phone's black is dark, and iOS allows notifications; none for a
  /// night after the free nights unless bought (P-2), since Dawn needs them like the rest.
  public static func schedule(
    _ state: DuskState, oled: Bool, permission: NotificationPermission, now: Date,
    calendar: Calendar, config: TollConfig = .defaults
  ) -> [DawnReminder] {
    guard state.dawn.on, state.dawn.reminder, oled, permission == .allowed,
      state.setupFinishedAt != nil, var sleep = state.sleepBlock
    else { return [] }
    // A held edit (B-3) applies when tonight's night ends, so every night after it uses its hours.
    let tonightEnds = state.runtime.active[sleep.id]
    if case .save(let draft) = state.pending[sleep.id] { sleep = draft }
    guard sleep.isOn else { return [] }
    let lock = sleep.schedule.locking(before: state.gap.upcoming, after: state.after.upcoming)
    var result: [DawnReminder] = []
    var cursor = max(now, tonightEnds ?? now)
    for _ in 0..<config.headsUp.nightsAhead {
      guard let start = lock.nextStart(after: cursor, calendar: calendar) else { break }
      cursor = start
      guard
        HeadsUp.entitled(
          state.trial, at: start, schedule: lock, calendar: calendar, config: config)
      else { break }
      result.append(
        DawnReminder(at: start, title: Copy.Dawn.reminderTitle, body: Copy.Dawn.reminderBody))
    }
    return result
  }
}
