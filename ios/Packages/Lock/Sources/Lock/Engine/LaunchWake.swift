import Foundation

/// A cold launch into the foreground wakes the engine twice: once as Dusk launches, which must run
/// for a launch in the background too (a place crossed), and again a moment later as the window
/// turns active. The second does the same reads and writes, two Keychain reads and a shield apply
/// included, before Tonight's first frame settles, and nothing has changed between them (D158).
public enum LaunchWake {
  /// Whether the foreground repeats the launch's wake: within `clock.launchRepeatSeconds` of it,
  /// and only the first foreground after it. A clock gone backwards isn't "just now". A launch
  /// that didn't read the state file (in the background before the first unlock, when the App
  /// Group's files are closed) did nothing the foreground's wake would: skipping it would leave
  /// Dusk on an empty state, setup's first screen for someone set up.
  public static func repeats(
    secondsSinceLaunch seconds: Double?, launchRead: Bool, config: LockConfig = .defaults
  ) -> Bool {
    guard let seconds, launchRead else { return false }
    return seconds >= 0 && seconds < config.clock.launchRepeatSeconds
  }
}
