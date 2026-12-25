import Foundation
import Promises

/// A time on the clock held as the moment a wheel needs, on a day in a zone where no hour is ever
/// skipped. 2:30 is 2:30 on every day of the year.
public enum WheelTime {
  public static let zone = TimeZone.gmt

  public static func date(_ time: TimeOfDay) -> Date {
    Date(timeIntervalSinceReferenceDate: Double(time.minutes) * 60)
  }

  public static func time(_ date: Date) -> TimeOfDay {
    TimeOfDay(minutes: Int((date.timeIntervalSinceReferenceDate / 60).rounded(.down)))
  }
}
