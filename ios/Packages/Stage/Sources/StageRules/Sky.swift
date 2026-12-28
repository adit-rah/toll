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
  /// Tonight's own page gets no night when nothing will lock, so no light hangs in its sky. Setting
  /// up keeps it: that's where it's first seen.
  public static func of(_ snapshot: Snapshot, home: Bool = false) -> Span? {
    let ended = snapshot.nights.compactMap(\.planned).first {
      $0.unlock <= snapshot.now
        && snapshot.now < $0.unlock.addingTimeInterval(StageNumbers.wakeMinutes * 60)
    }
    if let ended { return ended }
    // A daytime lock by itself isn't a night.
    let lock = snapshot.lock
    if lock.isOnlyDaytime(usual: snapshot.usual, at: snapshot.now, in: snapshot.calendar) {
      return nil
    }
    return home && !snapshot.lock.willLock ? nil : snapshot.lock.span
  }
}

extension LockStatus {
  fileprivate var willLock: Bool {
    switch state {
    case .notSetUp, .broken, .skipped, .paused, .away: false
    case .open, .due, .locked, .overdue, .waiting, .unlocked: true
    }
  }
}
