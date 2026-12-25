import Foundation
import Promises

extension TimeOfDay {
  /// How far forward from here to `other`, 0 to 1,439.
  func forward(to other: TimeOfDay) -> Int { (other.minutes - minutes + 1440) % 1440 }

  var isInDay: Bool { minutes >= Numbers.dayLockFrom && minutes < Numbers.dayLockUntil }

  init(of date: Date, in calendar: Calendar) {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    self.init(parts.hour ?? 0, parts.minute ?? 0)
  }

  /// To 10 minutes, and a time ending in 5 goes earlier, so nothing lands late.
  static func setup(_ minutes: Double) -> TimeOfDay {
    let step = Double(Numbers.setupRounding)
    return TimeOfDay(minutes: Int(((minutes - step / 2) / step).rounded(.up) * step))
  }
}

enum Clock {
  static func short(_ from: Double, _ to: Double) -> Double {
    let turned = (to - from + 720).truncatingRemainder(dividingBy: 1440)
    return (turned < 0 ? turned + 1440 : turned) - 720
  }

  /// The middle value of times of day, taken on a line centred where most of them are, so that
  /// 11:50 pm and 12:10 am have midnight between them and not noon.
  static func middle(_ times: [TimeOfDay]) -> Double {
    guard !times.isEmpty else { return 0 }
    let sorted = times.sorted()
    let angles = sorted.map { Double($0.minutes) / 1440 * 2 * .pi }
    let centre =
      atan2(angles.map(sin).reduce(0, +), angles.map(cos).reduce(0, +)) / (2 * .pi) * 1440
    let offsets = sorted.map { short(centre, Double($0.minutes)) }.sorted()
    let value = (centre + median(offsets)).truncatingRemainder(dividingBy: 1440)
    return value < 0 ? value + 1440 : value
  }

  static func median(_ values: [Double]) -> Double {
    let sorted = values.sorted()
    let n = sorted.count
    if n == 0 { return 0 }
    return n % 2 == 1 ? sorted[n / 2] : (sorted[n / 2 - 1] + sorted[n / 2]) / 2
  }

  /// Times as distances from their middle, sorted.
  private static func offsets(_ times: [TimeOfDay]) -> [Double] {
    let centre = middle(times)
    return times.map { short(centre, Double($0.minutes)) }.sorted()
  }

  /// Width of the middle half.
  static func halfSpread(_ times: [TimeOfDay]) -> Int {
    let d = offsets(times)
    guard !d.isEmpty else { return 0 }
    return Int((d[(3 * d.count) / 4] - d[d.count / 4]).rounded())
  }

  /// The distance from the middle that holds 8 in 10.
  static func within(_ times: [TimeOfDay]) -> Int? {
    let d = offsets(times).map(abs).sorted()
    guard d.count >= Numbers.nightsNeeded else { return nil }
    return Int(d[min(d.count - 1, (d.count * 8 + 9) / 10 - 1)].rounded())
  }

  /// A clock time on a calendar day. A time the clocks skip happens at the next minute there is, and a
  /// repeated one the first time.
  static func date(day: Night, at time: TimeOfDay, in calendar: Calendar) -> Date? {
    for late in 0...180 {
      let wanted = time.adding(late)
      if late > 0, wanted.minutes < time.minutes { break }
      let parts = DateComponents(
        year: day.year, month: day.month, day: day.day, hour: wanted.hour, minute: wanted.minute)
      if let date = calendar.date(from: parts), TimeOfDay(of: date, in: calendar) == wanted {
        return date
      }
    }
    return nil
  }

  /// When a clock time falls in a night: before noon is the next morning.
  static func date(night: Night, at time: TimeOfDay, in calendar: Calendar) -> Date? {
    date(day: time.minutes < 720 ? night.adding(1, in: calendar) : night, at: time, in: calendar)
  }

  /// The last time the clock read `time` at or before `moment`.
  static func date(_ time: TimeOfDay, before moment: Date, in calendar: Calendar) -> Date? {
    let parts = calendar.dateComponents([.year, .month, .day], from: moment)
    let day = Night(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    if let same = date(day: day, at: time, in: calendar), same <= moment { return same }
    return date(day: day.adding(-1, in: calendar), at: time, in: calendar)
  }

  /// The first time the clock reads `time` after `moment`.
  static func date(_ time: TimeOfDay, after moment: Date, in calendar: Calendar) -> Date? {
    let parts = calendar.dateComponents([.year, .month, .day], from: moment)
    let day = Night(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    if let same = date(day: day, at: time, in: calendar), same > moment { return same }
    return date(day: day.adding(1, in: calendar), at: time, in: calendar)
  }

  /// Nights from one to another. Plain arithmetic on the date, since this is asked very often.
  static func nights(from a: Night, to b: Night) -> Int { dayNumber(b) - dayNumber(a) }

  private static func dayNumber(_ night: Night) -> Int {
    let early = night.month <= 2
    let year = night.year - (early ? 1 : 0)
    let month = night.month + (early ? 9 : -3)
    return 365 * year + year / 4 - year / 100 + year / 400 + (153 * month + 2) / 5 + night.day
  }
}
