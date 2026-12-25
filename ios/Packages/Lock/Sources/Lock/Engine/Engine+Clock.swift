import Foundation

extension Engine {
  /// The time a reconcile decides by, and the latest a night end may be noted by.
  struct Trusted {
    var now: Date
    var endsBy: Date
  }

  /// During a block, the anchored time: setting the clock forward cannot end it, and setting it back
  /// cannot hold it past its real end (D12). With nothing on, the wall clock is taken and the anchor
  /// renewed. After a restart there is no anchor and the wall clock decides.
  ///
  /// A clock more than `clock.jumpMinutes` ahead of the anchored time was set forward (D130). The
  /// anchor it was set from is kept beside the new one (`runtime.clockJump`), and night ends are
  /// noted only up to the real time it reads, however many reconciles run and whatever starts
  /// meanwhile, so setting the clock forward and back can't skip a night. When the clock comes back
  /// within `jumpMinutes` of real time, the kept anchor is the anchor again, so a block that started
  /// by the forward time ends by real time. When real time reaches where the clock was set (a clock
  /// that was wrong and put right), or the phone restarts, the jump is let go.
  static func trustedNow(
    _ state: inout some LockHost, wall: Date, monotonic: MonotonicInstant?, config: LockConfig
  ) -> Trusted {
    let limit = TimeInterval(config.clock.jumpMinutes * 60)
    var jump = state.runtime.clockJump
    var real = jump?.from.now(monotonic)
    if let kept = jump {
      if let real, abs(wall.timeIntervalSince(real)) <= limit {
        state.runtime.clockAnchor = kept.from
        jump = nil
      } else if real.map({ $0 >= kept.to }) ?? true {
        jump = nil
      }
    }
    if jump == nil { real = nil }
    if jump == nil, let anchor = state.runtime.clockAnchor, let anchored = anchor.now(monotonic),
      wall.timeIntervalSince(anchored) > limit
    {
      jump = ClockJump(from: anchor, to: wall)
      real = anchored
    }
    state.runtime.clockJump = jump
    var now = wall
    if !state.runtime.active.isEmpty, let anchored = state.runtime.clockAnchor?.now(monotonic) {
      now = anchored
    } else {
      state.runtime.clockAnchor = monotonic.map { ClockAnchor(wall: wall, monotonic: $0) }
    }
    return Trusted(now: now, endsBy: real.map { min(now, $0) } ?? now)
  }

  /// Only ever moves forward: a clock set back must not make an ended occurrence look unfinished.
  /// A block's end as it was given counts too, once reached (`reached`): after a change of time
  /// zone it may be no occurrence's end on this calendar, and a zone further west mustn't lock
  /// that night again (D148).
  static func noteEnds(_ state: inout some LockHost, now: Date, calendar: Calendar) {
    var ends: [BlockID: Date] = [:]
    for block in state.lockBlocks {
      let latest = block.schedule.lastEnd(atOrBefore: now, calendar: calendar)
      let given = reached(block, state, by: now, calendar: calendar)
      ends[block.id] = [state.runtime.lastEnd[block.id], latest, given].compactMap { $0 }.max()
    }
    state.runtime.lastEnd = ends
  }
}
