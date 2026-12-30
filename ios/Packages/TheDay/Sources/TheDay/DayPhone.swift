import Foundation

/// What the day needs of iPhone. An event is only ever two times.
@MainActor public protocol DayPhone: AnyObject {
  /// Nil before iPhone has asked.
  var allowed: Bool? { get }
  /// Asks iPhone for `allowed`, away from the thread that draws. It's what iPhone said then until the
  /// next time.
  func readAhead() async
  func ask() async -> Bool
  func calendars() -> [NamedCalendar]
  func busy(in id: String, _ day: DateInterval) -> [DateInterval]
  /// Every timed event in every calendar that overlaps the span, but not a canceled one.
  func busy(_ span: DateInterval) -> [DateInterval]
  /// `busy`, read away from the thread that draws.
  func busyAhead(_ span: DateInterval) async -> [DateInterval]
  /// Called when the calendar changes.
  var changed: () -> Void { get set }
  /// One ring, in place of any before it. Nil takes it away.
  func ring(at: Date?) async
}

extension DayPhone {
  public func readAhead() async {}
  public func busyAhead(_ span: DateInterval) async -> [DateInterval] { busy(span) }
}
