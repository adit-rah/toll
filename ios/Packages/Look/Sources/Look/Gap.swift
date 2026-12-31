/// Space says what belongs together. There are eight gaps and no other, measured from letter to letter:
/// from the line one thing stands on to the top of the next one's capitals.
public enum Gap: Double, CaseIterable, Sendable {
  /// Two lines of one row.
  case lines = 10
  /// Two blocks: buttons or choices. And the two lines of a row in the night.
  case blocks = 12
  /// A label and its number, or a line and the button it explains.
  case label = 16
  /// A title and its words.
  case words = 20
  /// A button and the plain words by it.
  case byButton = 24
  /// Words and what they introduce, a list and its button.
  case introduces = 32
  /// Two groups.
  case groups = 48
  /// Two lists.
  case lists = 56

  /// What to put between two things whose own lines or rows already leave some of it empty: `above`
  /// is what's empty at the foot of the first, `below` at the head of the second. The one place this is
  /// worked out.
  public func between(_ above: Double, _ below: Double) -> Double { rawValue - above - below }
}
