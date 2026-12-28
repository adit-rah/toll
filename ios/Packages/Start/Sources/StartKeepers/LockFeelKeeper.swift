import Foundation
import LockSettingsPages
import Promises
import SavedFiles
import Start

/// Keeps the two switches, and makes a lock felt as they say.
public final class LockFeelKeeper: SavedKeeper<LockFeel.Kept>, LockFelt {
  private let feel: @MainActor (_ vibrate: Bool, _ note: Bool) -> Void

  public init(
    kept: URL?, files: any Filing,
    feel: @escaping @MainActor (_ vibrate: Bool, _ note: Bool) -> Void = { _, _ in }
  ) {
    self.feel = feel
    super.init(LockFeel.part, in: .lockFeel, kept: kept, files: files) { own, command in
      LockFeel.apply(command, to: &own)
    }
  }

  public func lockedByTap() {
    var own = OwnState()
    write(into: &own)
    feel(LockFeel.vibrates(own), LockFeel.playsNote(own))
  }
}
