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

struct BlocksSnapshotTests {
  @Test func rowsSayWhatEachBlockHoldsAndWhichIsOn() {
    var s = setUp(home: false)
    s.blocks[0].appCount = 4
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    arrive(&s, libraryPlace, date(2026, 11, 17, 9))
    run(&s, date(2026, 11, 17, 10))
    let blocks = BlocksSnapshot(state: s, now: date(2026, 11, 17, 10), calendar: london)
    // The night leads on its own, never as a row called "Sleep" (D68).
    #expect(blocks.night?.detail == "4 apps · Home")
    // A whole category is a category, not one more app (the audit).
    var categories = s
    categories.blocks[0].appCount = 2
    categories.blocks[0].categoryCount = 2
    #expect(
      BlocksSnapshot(state: categories, now: date(2026, 11, 17, 10), calendar: london).night?.detail
        == "2 categories · 2 apps · Home")
    #expect(blocks.night?.picture?.start.contains("10:30") == true)
    #expect(blocks.night?.state == .later)
    #expect(blocks.night?.stateText == "Tonight")
    #expect(blocks.others.map(\.id) == [BlockID("study")])
    #expect(blocks.others[0].state == .on)
    #expect(blocks.others[0].stateText == "On now")
    #expect(blocks.others[0].detail.hasPrefix("Library · 9"))
    #expect(blocks.others[0].detail.hasSuffix("· Weekdays"))
  }

  @Test func laterRowsNameTheirDay() {
    var s = setUp()
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    // Saturday noon: Study is Monday's.
    let saturday = BlocksSnapshot(state: s, now: date(2026, 11, 21, 12), calendar: london)
    #expect(saturday.night?.stateText == "Tonight")
    #expect(saturday.others[0].stateText.hasPrefix("Mon 9"))
    #expect(saturday.others[0].state == .later)
    // Thursday evening: Study is tomorrow, not today.
    let thursday = BlocksSnapshot(state: s, now: date(2026, 11, 19, 18), calendar: london)
    #expect(thursday.others[0].stateText.hasPrefix("Fri 9"))
    let friday = BlocksSnapshot(state: s, now: date(2026, 11, 20, 7), calendar: london)
    #expect(friday.others[0].stateText.hasPrefix("Today 9"))
  }

  @Test func theNightSaysWhenWeekendsDiffer() {
    var s = setUp()
    s.blocks[0].schedule = WeeklySchedule(rules: [
      .init(days: Weekday.schoolNights, window: usual),
      .init(days: Weekday.weekendNights, window: TimeWindow(start: time(23, 30), end: time(9))),
    ])
    let night = BlocksSnapshot(state: s, now: date(2026, 11, 17, 12), calendar: london).night
    #expect(night?.detail.hasSuffix("· Weekends differ") == true)
  }
}

/// What the rows say when a block doesn't run as its place suggests, or a change waits (#49).
struct BlockRowsTests {
  func withStudy() -> DuskState {
    var s = setUp(home: false)
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    arrive(&s, libraryPlace, date(2026, 11, 17, 8))
    return s
  }

  @Test func withoutLocationAPlacedBlockSaysAnywhere() {
    var s = withStudy()
    s.location = .scheduleOnly
    let blocks = BlocksSnapshot(state: s, now: date(2026, 11, 17, 8), calendar: london)
    #expect(blocks.night?.detail.contains("Anywhere") == true)
    #expect(blocks.others.allSatisfy { $0.detail.hasPrefix("Anywhere") })
    #expect(!blocks.others.contains { $0.detail.contains("Library") })
  }

  @Test func aHeldDeleteOrEditIsOnTheRow() {
    var s = withStudy()
    run(&s, date(2026, 11, 17, 10))
    _ = apply(.deleteBlock(BlockID("study")), &s, date(2026, 11, 17, 10))
    let row = BlocksSnapshot(state: s, now: date(2026, 11, 17, 10), calendar: london).others
      .first { $0.id == BlockID("study") }
    #expect(row?.detail.hasPrefix("Deleted at 5") == true)
    #expect(row?.state == .on)
    var edited = withStudy()
    run(&edited, date(2026, 11, 17, 10))
    var study = studyBlock()
    study.name = "Library"
    _ = apply(.saveBlock(study), &edited, date(2026, 11, 17, 10))
    let blocks = BlocksSnapshot(state: edited, now: date(2026, 11, 17, 10), calendar: london)
    #expect(blocks.others.first?.detail.hasPrefix("Changes apply at 5") == true)
  }
}
