import Foundation

/// What the pause sheet pauses (D136): one block, the one it was asked for where that's known (the
/// block screen's app, or the line on Tonight), and the others on that allow pauses, to change to.
public struct PauseChoice: Equatable, Sendable {
  public struct Option: Equatable, Sendable, Identifiable {
    public var id: BlockID
    public var kind: Block.Kind
    /// The block's name; the night's is said as "the night".
    public var name: String
    public var isNight: Bool
    public var supply: HomeSnapshot.Supply
    public var waitSeconds: Int
    public var minutes: Int

    /// The name the sheet's words use; nil is the night, said as "the night".
    public var spokenName: String? { isNight ? nil : name }
  }

  /// Every block on that allows pauses, the night first.
  public var options: [Option]
  /// The block being paused: the pause's own while one is under way. Nil with no block on that
  /// allows pauses: the sheet says there are none.
  public var chosen: Option?
  /// Another block that's on stays locked through this pause (D136), and the open sheet says so.
  /// False for a pause from before D136, which lifts every block.
  public var othersStay: Bool

  public init(state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults) {
    let on = state.activeBlocks.filter { $0.pauseRule(config.lock).allowed }
    options = (on.filter(\.isSleep) + on.filter { !$0.isSleep }).map { block in
      let rule = block.pauseRule(config.lock)
      return Option(
        id: block.id, kind: block.kind, name: block.name, isNight: block.isSleep,
        supply: HomeSnapshot.Supply(
          state: state, block: block, now: now, calendar: calendar, config: config),
        waitSeconds: rule.waitSeconds, minutes: rule.minutes)
    }
    let pick =
      state.door.flatMap { state.charged($0) }
      ?? DoorRules.target(state, asked: state.doorAskedFor, config: config.lock)?.id
    chosen = options.first { $0.id == pick } ?? (state.door == nil ? options.first : nil)
    // Under way, the pause's own block; one from before D136 has none and lifts them all.
    let paused: BlockID? = if let door = state.door { door.block } else { chosen?.id }
    othersStay = paused.map { id in state.activeBlocks.contains { $0.id != id } } ?? false
  }

  /// Chips to change block: only with more than one to choose from, and before a pause starts.
  public func offersChoice(_ state: DuskState) -> Bool { options.count > 1 && state.door == nil }
}
