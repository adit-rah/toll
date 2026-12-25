/// What the lock before this one called its timers and shields. None of this one's names is like them.
public enum OldNames {
  public static let shields = (0..<8).map { "block.\($0)" } + ["sleep", "blocks"]
  static let timers = ["w.", "s.", "t.", "door", "hold", "sleep."]

  static func isTimer(_ name: String) -> Bool { timers.contains { name.hasPrefix($0) } }
}
