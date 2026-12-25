import Foundation

/// An app on more than one block that's on (D142). A pause lifts only its own block's shield
/// (D136), so while another block still locks the app one pause can't open it, and it would be
/// spent for nothing. The block screen says why and offers none; its button, drawn before the
/// second block started, asks for none either.
extension LockHost {
  /// Of the active blocks naming the app on screen, those locking it now: before their end and not
  /// paused. A block whose end has passed (a shield the morning's wakes missed, D130) isn't one.
  public func blocksLocking(naming ids: [BlockID], now: Date) -> [Block] {
    activeBlocks.filter { block in
      ids.contains(block.id) && !isPaused(block.id)
        && (runtime.active[block.id].map { $0 > now } ?? false)
    }
  }

  /// The block the screen shows: the one locking the app when only one does, else as D136 chose
  /// (`shownBlock`), the night first.
  public func shieldBlock(naming ids: [BlockID], now: Date) -> Block? {
    let locking = blocksLocking(naming: ids, now: now)
    return locking.count == 1 ? locking[0] : shownBlock(naming: ids)
  }

  /// The time a reconcile now would decide by (D12, D130): while a block is on, the anchored time,
  /// so a clock set forward past a block's end neither ends it here nor sends its pause to another
  /// block while its shield stays. Read only; extensions compare blocks' ends against this.
  public func lockTime(clock: any TollClock, config: LockConfig = .defaults) -> Date {
    var copy = self
    return Engine.trustedNow(
      &copy, wall: clock.now, monotonic: clock.monotonic, config: config
    ).now
  }

  /// The state as a reconcile now would leave it, not saved: ShieldAction decides what to ask from
  /// this, so a block that has started but whose wake hasn't run yet is seen (D142).
  public func reconciled(clock: any TollClock, config: Config = .defaults) -> Self {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = clock.timeZone
    var copy = self
    Engine.reconcile(
      &copy, wall: clock.now, monotonic: clock.monotonic, calendar: calendar, cause: .doorAsked,
      config: config)
    return copy
  }
}

/// What the block screen's "Use a pause" asks Dusk for.
public enum PauseAsk: Equatable, Sendable {
  /// That block's pause, in Dusk's sheet; nil when it can't be told which, and the sheet picks.
  case block(BlockID?)
  /// More than one block surely locks the app: nothing is asked, so no pause is spent on it.
  case lockedByMore

  /// `naming`: the active blocks whose apps include the one on screen (`Blocklist.blocks`).
  /// `categoryOnly`: iOS handed the button the app's category alone, never the app (D140), so a
  /// block that keeps apps open inside it may be keeping this one: only blocks that keep nothing
  /// open surely lock it. Two of those, and no pause can open it; otherwise the one sure block,
  /// the one block naming it, or none, and the sheet picks. Never a button that does nothing for
  /// an app only one block locks.
  public init(
    state: (some LockHost)?, naming ids: [BlockID], categoryOnly: Bool = false, now: Date
  ) {
    guard let state else {
      self = .block(nil)
      return
    }
    let locking = state.blocksLocking(naming: ids, now: now)
    guard categoryOnly else {
      self =
        locking.count > 1 ? .lockedByMore : .block(state.shieldBlock(naming: ids, now: now)?.id)
      return
    }
    let sure = locking.filter { $0.keepsOpen == nil }
    if sure.count > 1 {
      self = .lockedByMore
    } else if let one = sure.first ?? (locking.count == 1 ? locking.first : nil) {
      self = .block(one.id)
    } else {
      self = .block(nil)
    }
  }
}
