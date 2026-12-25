import Foundation

/// A change that isn't in its file yet, as it's kept on the disk. Both are written as that file is, so a
/// later version of the app reads them the same way.
public struct WaitingSave: Codable, Sendable, Equatable {
  /// Nil when there was no file.
  public var was: Data?
  public var now: Data

  public init(was: Data?, now: Data) {
    self.was = was
    self.now = now
  }
}

/// How long something hasn't been saved. No names and nothing of what it was.
public struct Unsaved: Sendable, Equatable {
  /// The file's name on the one list.
  public let file: String
  public var since: Date
  public var tries: Int
}
