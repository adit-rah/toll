import Promises

/// Where the Friends widget finds what it shows. It can't load this part, so this part leaves it a note.
public protocol WidgetShelf: Sendable {
  /// False when it can't be left. What was there before may be gone then, and never stays by itself.
  func leave(_ note: FriendsWidgetNote) -> Bool
  /// True when nothing is there any more.
  func clear() -> Bool
  /// Asks iPhone to draw the widget again.
  func drawAgain()
}
