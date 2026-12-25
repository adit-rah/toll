import Foundation
import Promises

/// Everything one phone can say to another. There's no moment of writing in any of them, and none may
/// be added: a note says which night, never when.
public enum NoteContent: Codable, Sendable, Equatable {
  /// Both halves of an invitation: the answer to a link, and the answer to that.
  case hello(Hello)
  case said(Note, night: Night)
  /// `at` is the agreed time still to come, as a moment, because friends may be in two time zones.
  case turnInAsk(at: Date, night: Night)
  case turnInAnswer(yes: Bool, at: Date, night: Night)
  case lend(WindowID, night: Night)
  case gift(WindowID, receipt: Data)
  case window(WindowLook)
  case timeZone(String?)
  /// "By itself": the usual hour, sent once and again only when it changes. Nil switches it off.
  case goesOutAt(TimeOfDay?)
  case takeDown

  public struct Hello: Codable, Sendable, Equatable {
    public var name: String
    public var box: BoxAddress
    /// Lets the friend who reads this write back.
    public var pass: WritePass
    public var look: WindowLook
    public var timeZone: String?

    public init(name: String, box: BoxAddress, pass: WritePass, look: WindowLook, timeZone: String?)
    {
      self.name = name
      self.box = box
      self.pass = pass
      self.look = look
      self.timeZone = timeZone
    }
  }

  /// Whether the friend's iPhone may show a notification. Everything else waits in the widget and the
  /// app. This one bit is what the server and Apple learn about a note.
  public var shows: Bool {
    switch self {
    case .said(.goToBed, _), .turnInAsk, .turnInAnswer(yes: true, _, _), .gift: true
    default: false
    }
  }
}
