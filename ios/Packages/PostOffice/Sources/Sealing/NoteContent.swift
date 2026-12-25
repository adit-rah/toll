import Promises

extension NoteContent {
  /// Whether the friend's iPhone may show a notification. Everything else waits in the widget and the
  /// app. This one bit is what the server and Apple learn about a note.
  public var shows: Bool {
    switch self {
    case .said(.goToBed, _), .turnInAsk, .turnInAnswer(yes: true, _, _), .gift: true
    default: false
    }
  }
}
