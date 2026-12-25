import Foundation

/// Ends the earlier version's lock for good without touching anything it saved. Its extensions still
/// hold the lock's rules and would lock again from the saved state at their next wake, so a note goes
/// in a file of its own that they look for first.
public enum EndedLock {
  public static let file = "old-lock-ended"

  public static func isSet(at url: URL = AppGroup.file(file)) -> Bool {
    FileManager.default.fileExists(atPath: url.path)
  }

  /// The note first: stopping a timer can wake an extension, which has to find it. `lift` runs even
  /// if the note couldn't be written. False then.
  @discardableResult
  public static func end(at url: URL = AppGroup.file(file), lift: () -> Void) -> Bool {
    try? FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let noted = isSet(at: url) || (try? Data().write(to: url)) != nil
    lift()
    return noted
  }
}
