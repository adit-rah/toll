import Foundation

/// A lock's end is an instant, not a clock time (D148, #256). Occurrences are worked out on the
/// phone's calendar as it is now, so after a change of time zone the occurrence that locked may no
/// longer contain now, or may end at another instant. A block that's on keeps the end it was given
/// until real time reaches it; the next nights follow the new zone.
extension Engine {
  /// A daylight-saving night is up to an hour longer than its clock times say.
  static let daylightSavingMinutes = 60

  /// The end a block that's on was given, while now is before it. Read by the time the reconcile
  /// decides by: during a block, the anchored time (D12), so neither a zone nor a clock change ends
  /// it early. Not at all when the time reads before the block's last end seen, or further from
  /// its end than the block's longest hours: after a restart the wall clock decides (D12), and a
  /// clock set back there mustn't hold a lock longer than its hours would have.
  static func held(_ block: Block, _ state: DuskState, now: Date) -> Date? {
    guard let end = state.runtime.active[block.id], now < end else { return nil }
    if let last = state.runtime.lastEnd[block.id], now < last { return nil }
    let longest = (block.schedule.windows.map(\.minutes).max() ?? 0) + daylightSavingMinutes
    guard end.timeIntervalSince(now) <= TimeInterval(longest * 60) else { return nil }
    return end
  }

  /// The earliest end of a block that's on that its own windows, by this calendar, don't end at:
  /// DeviceActivity wakes the monitor by the wall clock, so after a change of time zone no window
  /// ends then. The monitor is woken there instead (B-4), and the end is kept for a wake that can't
  /// read the state (`NightEnd.liftsUnread`). Nil while every end is a window's.
  static func holdWake(_ state: DuskState, now: Date, calendar: Calendar) -> Date? {
    state.lockBlocks.compactMap { block -> Date? in
      guard let end = state.runtime.active[block.id], end > now else { return nil }
      let own = block.schedule.occurrence(
        containing: end.addingTimeInterval(-1), calendar: calendar)
      return own?.end == end ? nil : end
    }.min()
  }
}
