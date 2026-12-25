import Foundation
import Promises

/// The color words take on a window. The window decides which.
public enum SkyInk: Sendable, Equatable { case light, dark, locked }

public enum SkySpan {
  /// The night the window is drawn for. It eases out of the night for a while after the unlock, and
  /// only for as long as it's still given that night.
  public static func of(_ snapshot: Snapshot) -> Span? {
    let ended = snapshot.nights.compactMap(\.planned).first {
      $0.unlock <= snapshot.now
        && snapshot.now < $0.unlock.addingTimeInterval(StageNumbers.wakeMinutes * 60)
    }
    return ended ?? snapshot.lock.span
  }
}
