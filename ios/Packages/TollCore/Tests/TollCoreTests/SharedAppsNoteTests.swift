import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// The block editor's note on apps also on a block with overlapping hours (D142): the hours in
/// TollCore, the words for apps and categories.
struct SharedAppsNoteTests {
  let late = BlockID("late")
  let sleep = BlockID("sleep")

  func overlapping() -> DuskState { TwoBlocksTests().overlapping() }

  func weekly(_ days: Set<Weekday>, _ start: ClockTime, _ end: ClockTime) -> WeeklySchedule {
    WeeklySchedule(rules: [.init(days: days, window: TimeWindow(start: start, end: end))])
  }

  @Test func hoursOverlapAcrossDaysAndTheWeek() {
    let night = WeeklySchedule.everyDay(usual)
    #expect(BlockOverlap.overlap(night, .everyDay(TimeWindow(start: time(22), end: time(23)))))
    #expect(!BlockOverlap.overlap(night, weekly(Weekday.weekdays, time(9), time(17))))
    // Touching isn't overlapping: one ends as the other starts.
    #expect(!BlockOverlap.overlap(night, .everyDay(TimeWindow(start: time(7), end: time(9)))))
    #expect(
      !BlockOverlap.overlap(
        weekly([.saturday], time(9), time(17)), weekly(Weekday.weekdays, time(9), time(17))))
    // Sunday's late block runs into Monday's early one.
    #expect(
      BlockOverlap.overlap(
        weekly([.sunday], time(23), time(1)), weekly([.monday], time(0, 30), time(2))))
    #expect(
      !BlockOverlap.overlap(
        weekly([.sunday], time(23), time(1)), weekly([.tuesday], time(0, 30), time(2))))
  }

  /// The night's hours are its lock's: the minutes before sleep count.
  @Test func theNightsLeadCounts() {
    var s = setUp()
    let evening = Block(
      id: BlockID("evening"), name: "Evening", kind: .other, place: nil,
      schedule: .everyDay(TimeWindow(start: time(21), end: time(22))), apps: Data([3]))
    s.blocks.append(evening)
    #expect(BlockOverlap.others(evening, in: s).isEmpty)
    s.gap.minutes = 45
    #expect(BlockOverlap.others(evening, in: s).map(\.id) == [sleep])
    #expect(BlockOverlap.others(s.blocks[0], in: s).map(\.id) == [evening.id])
  }

  /// Blocks as they'd be saved: off ones and held deletes don't count; held edits do.
  @Test func othersAreOnAsTheyWouldBeSaved() {
    var s = overlapping()
    var draft = s.blocks[1]
    #expect(BlockOverlap.others(draft, in: s).map(\.id) == [sleep])
    draft.isOn = false
    #expect(BlockOverlap.others(draft, in: s).isEmpty)
    draft.isOn = true
    s.pending[sleep] = .delete
    #expect(BlockOverlap.others(draft, in: s).isEmpty)
    var moved = s.blocks[0]
    moved.schedule = .everyDay(TimeWindow(start: time(0), end: time(8)))
    s.pending[sleep] = .save(moved)
    #expect(BlockOverlap.others(draft, in: s).isEmpty)
    var other = s.blocks[1]
    other.id = BlockID("other")
    other.isOn = false
    s.blocks.append(other)
    #expect(BlockOverlap.others(s.blocks[0], in: s).map(\.id) == [late])
  }

  @Test func theNoteNamesTheBlocksTheNightLast() throws {
    let s = overlapping()
    let night = try #require(s.sleepBlock)
    let lateBlock = try #require(s.block(late))
    func note(_ apps: Int, _ categories: Int, _ blocks: [Block]) -> String? {
      BlockOverlap.note(.init(apps: apps, categories: categories, blocks: blocks))
    }
    #expect(note(0, 0, [night]) == nil)
    #expect(note(2, 0, []) == nil)
    #expect(
      note(2, 0, [night])
        == "2 of the apps you chose are also on your night. A pause can't open them while both are on."
    )
    #expect(
      note(1, 0, [lateBlock])
        == "1 of the apps you chose is also on Late. A pause can't open it while both are on.")
    #expect(
      note(3, 0, [night, lateBlock])
        == "3 of the apps you chose are also on Late and your night. A pause can't open them while more than one is on."
    )
    // Whole categories are said as categories, not counted as apps.
    #expect(
      note(0, 1, [night])
        == "1 of the categories you chose is also on your night. A pause can't open it while both are on."
    )
    #expect(
      note(2, 1, [night])
        == "2 apps and 1 category you chose are also on your night. A pause can't open them while both are on."
    )
    #expect(
      note(1, 2, [lateBlock]) == "1 app and 2 categories you chose are also on Late. "
        + "A pause can't open them while both are on.")
  }
}
