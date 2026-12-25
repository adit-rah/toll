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
}
