import Foundation

extension DuskState {
  /// A block's supply this week; nothing spent when it has none yet.
  public func supply(_ id: BlockID) -> UnlockSupply { supplies[id] ?? UnlockSupply() }

  /// Pauses left this week for this block (D136).
  public func pausesLeft(_ block: Block, now: Date, calendar: Calendar, config: TollConfig) -> Int {
    supply(block.id).left(
      block.pauseRule(config).weekly, now: now, calendar: calendar, config: config)
  }

  /// The pause is open, and lifts this block: its own, or one from before D136, which lifted
  /// every block.
  public func isPaused(_ id: BlockID) -> Bool {
    guard let door, door.phase == .open else { return false }
    return door.block.map { $0 == id } ?? true
  }

  /// The block a pause is charged to: its own, or the night for one from before D136, since the
  /// shared pool became the night's.
  public func charged(_ door: Door) -> BlockID? { door.block ?? sleepBlock?.id }

  /// Of the active blocks whose apps include the one on screen, the one whose shield is up: not
  /// paused, the night first (D136). With none named, any active block that isn't paused.
  public func shownBlock(naming ids: [BlockID]) -> Block? {
    let up = activeBlocks.filter { !isPaused($0.id) }
    let naming = up.filter { ids.contains($0.id) }
    return naming.first(where: \.isSleep) ?? naming.first ?? up.first(where: \.isSleep)
      ?? up.first ?? activeBlocks.first(where: \.isSleep) ?? activeBlocks.first
  }
}
