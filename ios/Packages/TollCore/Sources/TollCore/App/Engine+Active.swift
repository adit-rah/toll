import Foundation

/// Which blocks are on. A lock's end is an instant, not a clock time (D148, #256): occurrences are
/// worked out on the phone's calendar as it is now, so after a change of time zone the occurrence
/// that locked may no longer contain now, or may end at another instant. A block that's on keeps
/// the end it was given until real time reaches it; the next nights follow the new zone.
extension Engine {
  /// B-1 (D29): a block is on when entitled (or begun before the free nights ended, D141), Dusk not
  /// turned off, switched on, inside one of its occurrences, at its place (or it has none, or
  /// location is off, D37), and that occurrence began after its last end seen (B-4). The night's
  /// start the gap before bed (D76). A block already on keeps the end it was given, whatever zone
  /// the calendar is in now (`held`, D148), and an occurrence of the new zone can only make it
  /// later.
  static func activeOccurrences(_ state: DuskState, now: Date, calendar: Calendar)
    -> [BlockID: Date]
  {
    let freeUntil = state.trial.entitled ? nil : state.trial.accessEnded ?? .distantPast
    guard state.offs.inForce == nil else { return [:] }
    var active: [BlockID: Date] = [:]
    for block in state.lockBlocks where block.isOn && isAtPlace(block, state, now: now) {
      var end = held(block, state, now: now, calendar: calendar, freeUntil: freeUntil)
      if let occurrence = block.schedule.occurrence(containing: now, calendar: calendar),
        state.runtime.lastEnd[block.id].map({ occurrence.start >= $0 }) ?? true,
        freeUntil.map({ occurrence.start < $0 }) ?? true
      {
        end = max(end ?? occurrence.end, occurrence.end)
      }
      active[block.id] = end
    }
    return active
  }

  /// The end a block that's on was given, while now is before it: neither a zone nor a clock
  /// change ends it early. Not kept:
  /// - out of the free nights (`freeUntil`), unless it may have begun before they ended (D141): a
  ///   refund mid-lock lifts it at once, as D130's Off runs nothing;
  /// - when the time reads before the block's last end seen;
  /// - when now is further from the end than the block's longest hours, an hour more for a night
  ///   that may cross a daylight-saving change: when the end is another zone's (that zone's clocks
  ///   can't be read, so it errs toward holding), or this zone changes its clocks in them. After a
  ///   restart the wall clock decides (D12), and a clock set back then mustn't hold a lock in its
  ///   own zone longer than its hours; an end given by a clock set forward, put back since (D130),
  ///   is no lock's real end.
  static func held(
    _ block: Block, _ state: DuskState, now: Date, calendar: Calendar, freeUntil: Date?
  ) -> Date? {
    guard let end = state.runtime.active[block.id], now < end else { return nil }
    if let last = state.runtime.lastEnd[block.id], now < last { return nil }
    let hours = TimeInterval((block.schedule.windows.map(\.minutes).max() ?? 0) * 60)
    let hour = TimeInterval(3600)
    if let freeUntil, freeUntil <= end.addingTimeInterval(-hours - hour) { return nil }
    let changes = calendar.timeZone.nextDaylightSavingTimeTransition(
      after: end.addingTimeInterval(-hours - hour))
    let crosses = changes.map { $0 < end } == true
    let spare = crosses || !isOwnEnd(block, end, calendar: calendar) ? hour : 0
    return end.timeIntervalSince(now) <= hours + spare ? end : nil
  }

  /// The earliest end of a block that's on that its own windows, by this calendar, don't end at:
  /// DeviceActivity wakes the monitor by the wall clock, so after a change of time zone no window
  /// ends then. The monitor is woken there instead (B-4), and the end is kept for a wake that can't
  /// read the state (`NightEnd.liftsUnread`). Nil while every end is a window's.
  static func holdWake(_ state: DuskState, now: Date, calendar: Calendar) -> Date? {
    state.lockBlocks.compactMap { block -> Date? in
      guard let end = state.runtime.active[block.id], end > now else { return nil }
      return isOwnEnd(block, end, calendar: calendar) ? nil : end
    }.min()
  }

  /// An end one of the block's own occurrences on this calendar ends at. In one zone every end a
  /// block is given is; after a change of time zone mid-lock it may not be.
  static func isOwnEnd(_ block: Block, _ end: Date, calendar: Calendar) -> Bool {
    block.schedule.occurrence(containing: end.addingTimeInterval(-1), calendar: calendar)?.end
      == end
  }

  /// The blocks on by an end that isn't their own on this calendar, before this reconcile or
  /// after it (D148): the log marks them, so its readers keep such a lock's lines with the night
  /// it began in. Each state's end against its own hours, so an edit applied at the end isn't
  /// one. Empty in one zone.
  static func heldElsewhere(before: DuskState, after: DuskState, calendar: Calendar) -> [BlockID] {
    func elsewhere(_ state: DuskState) -> Set<BlockID> {
      Set(
        state.lockBlocks.filter { block in
          state.runtime.active[block.id].map { !isOwnEnd(block, $0, calendar: calendar) } ?? false
        }.map(\.id))
    }
    return elsewhere(before).union(elsewhere(after)).sorted { $0.raw < $1.raw }
  }

  /// An end a block was given is reached, and noted as its last end (B-4), unless one of its
  /// occurrences on this calendar holds it: that occurrence continues the lock, and is never
  /// refused by it (D148). Moved west, a night here that began before the end carries it on.
  static func reached(_ block: Block, _ state: DuskState, by now: Date, calendar: Calendar)
    -> Date?
  {
    guard let end = state.runtime.active[block.id], end <= now,
      block.schedule.occurrence(containing: end, calendar: calendar) == nil
    else { return nil }
    return end
  }
}
