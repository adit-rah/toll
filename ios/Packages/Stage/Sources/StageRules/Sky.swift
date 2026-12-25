import Foundation
import Look
import Promises

/// The color words take on a window. The window decides which.
public enum SkyInk: Sendable, Equatable { case light, dark, locked }

/// What the window says about itself, for the page drawn over and under it.
public struct SkyLook: Sendable, Equatable {
  public let ink: SkyInk
  /// The color at its bottom edge, carried on down under a question or a list.
  public let ground: RGB?

  public init(_ ink: SkyInk, ground: RGB? = nil) {
    self.ink = ink
    self.ground = ground
  }
}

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
