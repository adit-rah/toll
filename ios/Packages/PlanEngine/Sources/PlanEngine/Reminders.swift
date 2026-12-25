import Foundation

/// Which lines of a plan may make a sound. Coffee, lights and tasks never do: they change the widget
/// and the home screen.
public enum Reminders {
  public enum Wanted: String, Sendable { case task, coffee, lights, review, lock }

  public static func notifies(_ wanted: Wanted) -> Bool { wanted == .review || wanted == .lock }

  /// One that asks for nothing can't be ignored, so it never leads to a quiet week.
  public static func canBeIgnored(_ wanted: Wanted) -> Bool { wanted != .lock }
}
