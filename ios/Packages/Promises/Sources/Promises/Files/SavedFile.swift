import Foundation

/// One entry in the list of every file the app can write. "Delete everything", backups and the privacy
/// page are checked against that list, and a file that isn't on it fails the tests.
public struct SavedFile: Sendable, Hashable, Identifiable {
  public let id: String
  public let holds: String
  public let writer: Writer
  public let kept: Kept
  /// Off unless there's a reason. A file about health is never in a backup.
  public let inBackup: Bool
  public let aboutHealth: Bool

  public init(
    _ id: String, holds: String, writer: Writer, kept: Kept, inBackup: Bool = false,
    aboutHealth: Bool = false
  ) {
    self.id = id
    self.holds = holds
    self.writer = writer
    self.kept = kept
    self.inBackup = inBackup && !aboutHealth
    self.aboutHealth = aboutHealth
  }

  public enum Writer: String, Sendable { case lock, plan, app, messages, friends, windows, evening }
  public enum Kept: Sendable, Hashable {
    case always, untilDeleted
    case days(Int)
    case whileTrue
  }
}
