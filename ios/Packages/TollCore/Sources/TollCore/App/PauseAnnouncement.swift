import Foundation

/// What VoiceOver is told as a pause moves on (D139): when its wait starts, and when the wait ends
/// and the apps open. The countdown between speaks only every 30 seconds, so without these the
/// wait's start and the opening would pass in silence. Cancelling, Lock again and the pause's end
/// say nothing here: the screen that follows them says it.
public enum PauseAnnouncement {
  /// The words for a change of the pause's phase from `before` to the state's, or nil.
  public static func text(
    from before: Door.Phase?, state: DuskState, config: TollConfig = .defaults
  ) -> String? {
    guard let door = state.door, door.phase != before else { return nil }
    switch door.phase {
    case .waiting:
      let seconds = door.wait(config.lock)
      return Copy.Door.waitStartedSpoken(minutes: seconds / 60, seconds: seconds % 60)
    case .open:
      guard let expiresAt = door.expiresAt else { return nil }
      return Copy.Door.openedSpoken(until: Copy.time(expiresAt), block: name(door, in: state))
    }
  }

  /// A day block's name; nil for the night, and for a pause from before D136, which lifted every
  /// block and is said as the night's.
  private static func name(_ door: Door, in state: DuskState) -> String? {
    guard let id = door.block, let block = state.block(id), !block.isSleep else { return nil }
    return block.name
  }
}
