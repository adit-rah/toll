/// How a change that waited goes into its file. `was` is what the file had when the change was made,
/// `now` is what it should have, and `there` is what it has by now. Nil means the change is out of
/// date, and it's let go.
public struct Join<Value: Sendable>: Sendable {
  public typealias Joined = @Sendable (_ was: Value?, _ now: Value, _ there: Value?) -> Value?

  let joined: Joined
  let isOnlyWriter: Bool

  /// The file once the change is in it.
  public func joined(_ was: Value?, _ now: Value, _ there: Value?) -> Value? {
    joined(was, now, there)
  }

  /// Only the app's own screens write the file. The whole of it is put back, and only where nothing has
  /// changed: a file that's gone was deleted, and one that differs is newer.
  public static func whole() -> Self where Value: Equatable {
    Join(joined: { was, now, there in there == was ? now : nil }, isOnlyWriter: true)
  }

  /// Something else writes the file too, such as a widget. Only what was changed goes in, on top of what
  /// the others wrote.
  public static func changes(_ joined: @escaping Joined) -> Self {
    Join(joined: joined, isOnlyWriter: false)
  }
}
