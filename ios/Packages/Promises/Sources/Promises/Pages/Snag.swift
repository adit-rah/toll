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

  /// The files the report is about, from the one list.
  public var files: [File] = []
  /// The top lines of the newest crash. Empty when there's none, or nobody can tell.
  public var frames: [String] = []

  public init(
    app: String, iOS: String, phone: String, events: [Event], files: [File] = [],
    frames: [String] = []
  ) {
    self.files = files
    self.frames = frames
    self.app = app
    self.iOS = iOS
    self.phone = phone
    self.events = events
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
    /// Which file on the one list, never a path. Nil when it isn't about one, or isn't known.
    public var file: SavedFile.ID?
    /// iPhone's name and number for it, such as "NSCocoaErrorDomain 640", never the error's own text.
    public var error: String?

    public init(
      _ what: What, times: Int, last: Date?, file: SavedFile.ID? = nil, error: String? = nil
    ) {
      self.file = file
      self.error = error
      self.what = what
      self.times = times
      self.last = last
    }
  }

  public enum What: Sendable, Equatable {
    /// It never got to its first page.
    case didntOpen
    /// It opened, and what it has to read first doesn't answer.
    case cantRead
    /// Something couldn't be saved.
    case notSaved
    /// Something that was saved is gone.
    case lost
    case crashed
  }
}
