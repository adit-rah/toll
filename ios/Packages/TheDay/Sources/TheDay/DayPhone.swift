import Foundation

/// What the day needs of iPhone. An event is only ever two times.
@MainActor public protocol DayPhone: AnyObject {
  /// Nil before iPhone has asked.
  var allowed: Bool? { get }
  func ask() async -> Bool
  func calendars() -> [NamedCalendar]
  func busy(in id: String, _ day: DateInterval) -> [DateInterval]
  /// One ring, in place of any before it. Nil takes it away.
  func ring(at: Date?) async
}
