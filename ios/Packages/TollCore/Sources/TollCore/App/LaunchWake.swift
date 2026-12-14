import Foundation

/// A cold launch into the foreground wakes the engine twice: once as Dusk launches, which must run
/// for a launch in the background too (a place crossed), and again a moment later as the window
/// turns active. The second does the same reads and writes, two Keychain reads and a shield apply
/// included, before Tonight's first frame settles, and nothing has changed between them (D158).
public enum LaunchWake {
  /// Whether the foreground repeats the launch's wake: within `clock.launchRepeatSeconds` of it,
  /// and only the first foreground after it. A clock gone backwards isn't "just now".
  public static func repeats(secondsSinceLaunch seconds: Double?, config: TollConfig = .defaults)
    -> Bool
  {
    guard let seconds else { return false }
    return seconds >= 0 && seconds < config.clock.launchRepeatSeconds
  }
}
