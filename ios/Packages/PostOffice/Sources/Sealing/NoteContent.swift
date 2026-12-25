import Foundation
import Promises

extension NoteContent {
  /// Whether the friend's iPhone may show a notification. Everything else waits in the widget and the
  /// app. This one bit is what the server and Apple learn about a note.
  public var shows: Bool {
    switch self {
    // An answer goes the same way whether it's yes or no, or this bit would be the answer.
    case .said(.goToBed, _), .turnInAsk, .turnInAnswer, .gift: true
    default: false
    }
  }

  /// Whether every word in this is one the app or the iPhone chose. A time zone or a window's id is
  /// text, and text could otherwise be anything.
  var isPlain: Bool {
    switch self {
    case .hello(let hello): Plain.window(hello.look.window.rawValue) && Plain.zone(hello.timeZone)
    case .window(let look): Plain.window(look.window.rawValue)
    case .lend(let window, _), .gift(let window, _): Plain.window(window.rawValue)
    case .timeZone(let zone): Plain.zone(zone)
    case .said, .turnInAsk, .turnInAnswer, .goesOutAt, .takeDown: true
    }
  }
}

enum Plain {
  static func window(_ id: String) -> Bool {
    (1...40).contains(id.count)
      && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) }
  }

  /// Nil is "not shared".
  static func zone(_ id: String?) -> Bool { id.map { TimeZone(identifier: $0) != nil } ?? true }
}
