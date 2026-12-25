import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// The night's day chips say which nights they are (the audit).
struct NightSpanTests {
  @Test func nightsReadAsNights() {
    #expect(
      Copy.Blocks.nightSpan(Weekday.schoolNights, crossesMidnight: true)
        == "Sun–Thu night → Mon–Fri morning")
    #expect(
      Copy.Blocks.nightSpan(Weekday.weekendNights, crossesMidnight: true)
        == "Fri–Sat night → Sat–Sun morning")
    #expect(Copy.Blocks.nightSpan([.sunday], crossesMidnight: true) == "Sun night → Mon morning")
    #expect(
      Copy.Blocks.nightSpan([.monday, .wednesday], crossesMidnight: false) == "Mon, Wed")
    #expect(Copy.Blocks.nightSpan(Weekday.all, crossesMidnight: true) == "Every night")
    // Sleep in the day (D151): a 4 pm wake isn't a morning.
    #expect(
      Copy.Blocks.nightSpan(Weekday.schoolNights, crossesMidnight: true, wake: time(16))
        == "Sun–Thu night → Mon–Fri afternoon")
    #expect(
      Copy.Blocks.nightSpan([.friday], crossesMidnight: true, wake: time(7))
        == "Fri night → Sat morning")
    #expect(Copy.Blocks.nightSpan([], crossesMidnight: true) == nil)
  }
}

struct BlockLimitsTests {
  @Test func appsAndSitesCountCategoriesDoNot() {
    var s = setUp()
    s.blocks[0].appCount = 4
    s.blocks[0].categoryCount = 2
    var study = studyBlock()
    study.appCount = 3
    study.categoryCount = 5
    let limits = BlockLimits(state: s, draft: study)
    #expect(limits.appsUsed == 7)
    #expect(limits.appsOver == 0)
  }

  @Test func blocksWithTheSameHoursShareAWindow() {
    var s = setUp()
    s.blocks.append(studyBlock())
    var twin = studyBlock()
    twin.id = BlockID("twin")
    s.blocks.append(twin)
    let limits = BlockLimits(state: s)
    #expect(limits.windowsUsed == 2)
    #expect(limits.canAddBlock)
  }

  @Test func eightWindowsTurnNewBlockOff() {
    var s = setUp()
    for hour in 8..<15 {
      var block = studyBlock()
      block.id = BlockID("b\(hour)")
      block.schedule = .everyDay(
        TimeWindow(start: ClockTime(hour: hour), end: ClockTime(hour: hour, minute: 30)))
      s.blocks.append(block)
    }
    let limits = BlockLimits(state: s)
    #expect(limits.windowsUsed == 8)
    #expect(!limits.canAddBlock)
  }
}
