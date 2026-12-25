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

  public init(app: String, iOS: String, phone: String, events: [Event]) {
    self.app = app
    self.iOS = iOS
    self.phone = phone
    self.events = events
  }

  public struct Event: Sendable, Equatable {
    public var what: What
    /// How often it came back.
    public var times: Int
    /// Told as a day and never as a time, which could say when someone was up.
    public var last: Date?

    public init(_ what: What, times: Int, last: Date?) {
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
  }
}
