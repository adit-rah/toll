/// Timers the app starts that aren't the lock's. Nothing that tidies up the lock's timers may stop
/// one: what it started would have no end.
public enum OtherTimers {
  public static func owns(_ name: String) -> Bool { name.hasPrefix("phonetest.") }
}
