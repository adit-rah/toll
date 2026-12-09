import Foundation

/// An app on more than one block that's on (D142). A pause lifts only its own block's shield
/// (D136), so while another block still locks the app one pause can't open it, and it would be
/// spent for nothing. The block screen says why and offers none; its button, drawn before the
/// second block started, asks for none either.
extension DuskState {
  /// Of the active blocks naming the app on screen, those locking it now: before their end and not
  /// paused. A block whose end has passed (a shield the morning's wakes missed, D130) isn't one.
  public func blocksLocking(naming ids: [BlockID], now: Date) -> [Block] {
    activeBlocks.filter { block in
      ids.contains(block.id) && !isPaused(block.id)
        && (runtime.active[block.id].map { $0 > now } ?? false)
    }
  }
}

/// What the block screen's "Use a pause" asks Dusk for.
public enum PauseAsk: Equatable, Sendable {
  /// That block's pause, in Dusk's sheet; nil when the state couldn't be read, and the sheet picks.
  case block(BlockID?)
  /// More than one block locks the app: nothing is asked, so no pause is spent on it.
  case lockedByMore

  /// `naming`: the active blocks whose apps include the one on screen (`Blocklist.blocks`).
  public init(state: DuskState?, naming ids: [BlockID], now: Date) {
    guard let state else {
      self = .block(nil)
      return
    }
    self =
      state.blocksLocking(naming: ids, now: now).count > 1
      ? .lockedByMore : .block(state.shownBlock(naming: ids)?.id)
  }
}
