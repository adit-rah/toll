import Foundation
import Testing
import Words

private func calendar(_ zone: String) -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
  return calendar
}

/// Where the clocks jump at midnight, a day starts at 1:00 and the next one is 23 hours later.
@Test(arguments: ["America/Santiago", "America/Havana", "Africa/Cairo", "Asia/Beirut"])
func theDayAfterIsTomorrowEverywhere(zone: String) throws {
  let calendar = calendar(zone)
  var noon = try #require(
    calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 12)))
  var wrong: [String] = []
  for _ in 0..<365 {
    let next = try #require(calendar.date(byAdding: .day, value: 1, to: noon))
    let said = Format.day(next, now: noon, in: calendar)
    if said != "tomorrow" { wrong.append("\(noon): \(said)") }
    noon = next
  }
  #expect(wrong == [])
}

/// Friday at 10 am, "tomorrow at midnight" is heard as the end of Saturday, a day late.
@Test func midnightTonightIsNotTomorrows() throws {
  let calendar = calendar("America/Toronto")
  let now = try #require(
    calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10)))
  let midnight = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 26)))
  #expect(Format.moment(midnight, now: now, in: calendar) != "tomorrow at midnight")
}
