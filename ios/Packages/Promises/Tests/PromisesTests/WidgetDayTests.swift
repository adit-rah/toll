import Foundation
import Promises
import StandIns
import Testing

private let person = People.cantStopThinking
private let calendar = person.calendar
private let noon =
  Night(year: 2026, month: 12, day: 23).date(at: TimeOfDay(13, 0), in: calendar) ?? .distantPast

private let day = WidgetDay(
  StandInPlan(person), at: noon, calendar: calendar, usual: StandInLock(person).usual(),
  window: .rooftops, sky: .toronto)

@Test func theWidgetsDayHoldsAWeekOfTimesAndNothingOfWhy() throws {
  let text = String(decoding: try JSONEncoder().encode(day), as: UTF8.self)
  #expect(day.days.count == 7)
  #expect(day.days.first?.night == Night(year: 2026, month: 12, day: 23))
  #expect(day.days.allSatisfy { !$0.lines.isEmpty })
  #expect(!text.contains("reason") && !text.contains("beforeSleep") && !text.contains("Waking"))
  #expect(try JSONDecoder().decode(WidgetDay.self, from: Data(text.utf8)) == day)
}

@Test func theWidgetsDayRunsOut() {
  var elsewhere = calendar
  elsewhere.timeZone = TimeZone(identifier: "Pacific/Chatham") ?? .gmt
  #expect(day.holds(at: noon, in: calendar))
  #expect(day.holds(at: noon.addingTimeInterval(6 * 86_400), in: calendar))
  #expect(!day.holds(at: noon.addingTimeInterval(8 * 86_400), in: calendar))
  #expect(!day.holds(at: noon.addingTimeInterval(-60), in: calendar))
  #expect(!day.holds(at: noon, in: elsewhere))
}
