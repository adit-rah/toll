import Foundation

extension HomeSnapshot {
  /// A block other than the night that's on now (D68, #89): Tonight's one quiet line about other
  /// blocks, under the state, with that block's own pauses and its own Pause (D136). Nothing else on
  /// Tonight mentions them.
  public struct OtherBlock: Equatable, Sendable {
    public enum Action: Equatable, Sendable {
      /// Opens the pause sheet for `block`: while none is under way, or to see this block's wait.
      case pause
      /// This block's pause is open: lock now, as the sheet's button does.
      case lockAgain
    }

    /// The block that ends last, or the paused one, for the line's glyph.
    public var kind: Block.Kind
    /// "Study on until 5:00 pm", "2 blocks on until 5:00 pm", or "Study paused until 11:10 am".
    public var text: String
    /// The block its button is for; nil with several on, where the pause sheet picks.
    public var block: BlockID?
    /// That block's pauses, drawn as dots beside the button; nil with several on, or with none
    /// allowed.
    public var supply: Supply?
    /// "2 of 3 pauses left for Study".
    public var spoken: String?
    /// Nil at 0 left, with none allowed, or while another block's pause is under way (D-7).
    public var action: Action?
    /// The block's pause is open: the pause glyph leads, not the lock.
    public var paused = false
  }

  /// The other blocks on now, as one line: a paused one names its pause, else the one that ends
  /// last names the time. One block on carries its own pauses; several share the sheet's choice.
  static func otherBlock(
    _ state: DuskState, now: Date, calendar: Calendar, config: TollConfig
  ) -> OtherBlock? {
    guard state.trial.entitled || state.isBlocking, state.off(at: now) == nil else { return nil }
    let on = state.blocks.filter { !$0.isSleep }.compactMap { block in
      state.runtime.active[block.id].map { (block, $0) }
    }
    if let (block, end) = on.first(where: { state.isPaused($0.0.id) }), state.door?.block != nil,
      let until = state.door?.expiresAt
    {
      let supply = Supply(state: state, block: block, now: now, calendar: calendar, config: config)
      return OtherBlock(
        kind: block.kind,
        text: Copy.Home.otherBlockPaused(
          block.name, until: Copy.time(min(until, end), in: calendar)),
        block: block.id, supply: supply,
        spoken: Copy.Door.pausesLeftFor(block.name, supply.left, of: supply.max),
        action: .lockAgain, paused: true)
    }
    guard let (last, end) = on.max(by: { $0.1 < $1.1 }) else { return nil }
    let time = Copy.time(end, in: calendar)
    guard on.count == 1 else {
      // The sheet picks which; one at a time (D-7).
      let any = on.contains {
        state.pausesLeft($0.0, now: now, calendar: calendar, config: config.lock) > 0
      }
      return OtherBlock(
        kind: last.kind, text: Copy.Home.otherBlocksOn(on.count, until: time), block: nil,
        supply: nil, spoken: nil, action: any && state.door == nil ? .pause : nil)
    }
    let allowed = last.pauseRule(config.lock).allowed
    let supply =
      allowed
      ? Supply(state: state, block: last, now: now, calendar: calendar, config: config) : nil
    // While its own wait runs, Pause brings the sheet back, as the night's does.
    let free = state.door == nil || state.door?.block == last.id
    return OtherBlock(
      kind: last.kind, text: Copy.Home.otherBlockOn(last.name, until: time), block: last.id,
      supply: supply,
      spoken: supply.map { Copy.Door.pausesLeftFor(last.name, $0.left, of: $0.max) },
      action: (supply?.left ?? 0) > 0 && free ? .pause : nil)
  }
}
