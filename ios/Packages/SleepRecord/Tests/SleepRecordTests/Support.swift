import Foundation
import Promises
import SleepRecord

let toronto = "America/Toronto"

func calendar(_ zone: String = toronto) -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
  return calendar
}

/// A moment by the clock of `zone`, in December 2026 unless said.
func at(
  _ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12, year: Int = 2026,
  zone: String = toronto
) -> Date {
  calendar(zone).date(
    from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

func asleep(
  _ start: Date, _ end: Date, from source: String = "watch",
  device: SleepSample.Device = .watch, typed: Bool = false, zone: String? = nil
) -> SleepSample {
  SleepSample(
    start: start, end: end, kind: .asleep, device: device, source: source, typed: typed,
    zone: zone)
}

func read(_ samples: [SleepSample], now: Date = at(30, 12), zone: String = toronto) -> [SleepDay] {
  Nights.read(samples, phone: stayed(zone, until: now), now: now)
}

/// A phone that was first looked at in September and has stayed in `zone`.
func stayed(_ zone: String = toronto, until now: Date) -> ZoneLog {
  var log = ZoneLog()
  log.saw(zone, at: now.addingTimeInterval(-90 * 86_400))
  log.saw(zone, at: now)
  return log
}

func day(_ asleep: Date, _ wake: Date, zone: String = toronto) -> SleepDay {
  SleepDay(asleep: asleep, wake: wake, zone: zone)
}
