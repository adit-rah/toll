import Promises

/// What the lock before this one called its timers and shields. None of this one's names is like them.
public enum OldNames {
  public static let shields = (0..<8).map { "block.\($0)" } + ["sleep", "blocks"]
  static let timers = ["w.", "s.", "t.", "door", "hold", "sleep."]

  static func isTimer(_ name: String) -> Bool { timers.contains { name.hasPrefix($0) } }
}

/// Once there's a book, nothing looks for what the earlier lock shut. So whoever lets someone out opens it too, and
/// whoever goes on with what another began.
extension LockRun {
  /// Takes down the earlier lock's shields and timers by their own names, and nothing of this one's.
  func endOld() {
    phone.liftOld()
    let old = phone.runningTimers().filter(OldNames.isTimer)
    if !old.isEmpty { phone.stop(old.sorted()) }
  }

  /// A way out may have ended before it got to these. It left its mark, or its look a minute later, or, when it was
  /// the lock's own, a look that was cut off.
  func mayHaveLeftOld(_ wake: LockWake, marks: [String], wasCutOff: Bool) -> Bool {
    if wasCutOff || !marks.isEmpty { return true }
    guard case .timer(let name, _) = wake else { return false }
    return LockBook.isLookSoon(name)
  }

  /// Someone pressed the button on a locked app, and this lock holds none shut.
  func isHeldByOld(_ wake: LockWake, _ command: LockCommand?, _ result: LockResult?) -> Bool {
    wake == .tap && command == nil && result?.isShut == false
  }
}
