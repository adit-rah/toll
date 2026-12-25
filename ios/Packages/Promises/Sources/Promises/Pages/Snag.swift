import Foundation

/// Something went wrong with the app itself. It's all that "Share what happened" may ever show or send,
/// so it has no room for a name, a time of a night, an app, a place or an answer.
public struct Snag: Sendable, Equatable {
  /// "1.0.39 (42)".
  public var app: String
  /// "26.5".
  public var iOS: String
  /// The kind of iPhone, as Apple numbers them: "iPhone18,1". Never what someone named it.
  public var phone: String
  /// Newest last.
  public var events: [Event]
  /// The app's own files, by their names on the one list.
  public var files: [File]
  /// Where the newest crash was: the top lines of the program, and nothing it was working on.
  public var frames: [String]

  public init(
    app: String, iOS: String, phone: String, events: [Event], files: [File] = [],
    frames: [String] = []
  ) {
    self.app = app
    self.iOS = iOS
    self.phone = phone
    self.events = events
    self.files = files
    self.frames = frames
  }

  public struct File: Sendable, Equatable {
    public var name: SavedFile.ID
    public var bytes: Int

    public init(name: SavedFile.ID, bytes: Int) {
      self.name = name
      self.bytes = bytes
    }
  }

  public struct Event: Sendable, Equatable {
    public var what: What
    /// How often it came back.
    public var times: Int
    /// Told as a day and never as a time, which could say when someone was up.
    public var last: Date?
    /// Which file it was about, by its name on the one list.
    public var file: SavedFile.ID?
    /// iPhone's own number for it, such as "NSCocoaErrorDomain 640". Never the error's words, which can
    /// have a path in them.
    public var error: String?

    public init(
      _ what: What, times: Int, last: Date?, file: SavedFile.ID? = nil, error: String? = nil
    ) {
      self.what = what
      self.times = times
      self.last = last
      self.file = file
      self.error = error
    }
  }

  public enum What: Sendable, Equatable {
    /// It never got to its first page.
    case didntOpen
    /// It opened, and what it has to read first doesn't answer.
    case cantRead
    /// Something they changed is only in memory, or beside its file.
    case notSaved
    /// A file, or part of one, couldn't be read any more.
    case lost
    /// iPhone says the app stopped.
    case crashed
  }
}
