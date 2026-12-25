import Foundation

/// A change that isn't in its file yet, as it's kept on the disk. Both are written as that file is, so a
/// later version of the app reads them the same way.
public struct WaitingSave: Codable, Sendable, Equatable {
  /// Nil when there was no file, and empty when nothing in it could be read.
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
  public var last: Date
  public var tries: Int
  /// iPhone's name and number for it, and none of its words. Nil when the file couldn't be opened just
  /// then, which has no number.
  public var error: String?

  public init(file: String, since: Date, last: Date, tries: Int, error: String?) {
    self.file = file
    self.since = since
    self.last = last
    self.tries = tries
    self.error = error
  }
}

/// A file that was read here and had something in it nobody can read any more.
public struct Lost: Sendable, Equatable {
  /// The file's name on the one list.
  public let file: String
  public let at: Date

  public init(file: String, at: Date) {
    self.file = file
    self.at = at
  }
}
