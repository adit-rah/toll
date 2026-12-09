import Foundation

extension Engine {
  /// The time a reconcile decides by, and the latest a night end may be noted by.
  struct Trusted {
    var now: Date
    var endsBy: Date
  }

  /// During a block, the anchored time: setting the clock forward cannot end it, and setting it back
  /// cannot hold it past its real end (D12). With nothing on, the wall clock is taken and the anchor
  /// renewed, unless the wall clock is more than `clock.jumpMinutes` ahead of the anchored time: it
  /// was set forward, so the anchor is kept and night ends are noted only up to the anchored time,
  /// and setting it forward and back can't skip a night (D130). After a restart there is no anchor
  /// and the wall clock decides.
  static func trustedNow(
    _ state: inout DuskState, wall: Date, monotonic: MonotonicInstant?, config: TollConfig
  ) -> Trusted {
    let anchored = state.runtime.clockAnchor?.now(monotonic)
    if !state.runtime.active.isEmpty, let anchored {
      return Trusted(now: anchored, endsBy: anchored)
    }
    if let anchored, wall.timeIntervalSince(anchored) > TimeInterval(config.clock.jumpMinutes * 60)
    {
      return Trusted(now: wall, endsBy: anchored)
    }
    state.runtime.clockAnchor = monotonic.map { ClockAnchor(wall: wall, monotonic: $0) }
    return Trusted(now: wall, endsBy: wall)
  }

  /// Only ever moves forward: a clock set back must not make an ended occurrence look unfinished.
  static func noteEnds(_ state: inout DuskState, now: Date, calendar: Calendar) {
    var ends: [BlockID: Date] = [:]
    for block in state.lockBlocks {
      let latest = block.schedule.lastEnd(atOrBefore: now, calendar: calendar)
      ends[block.id] = [state.runtime.lastEnd[block.id], latest].compactMap { $0 }.max()
    }
    state.runtime.lastEnd = ends
  }
}
