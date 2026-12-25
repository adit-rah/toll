import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D151's schema 13: nights saved before it, filed on their evenings, are moved to the days their
/// sleep starts, so existing schedules get the right hours without the person doing anything.
struct WeekdayNightMigrationTests {
  /// How setup, Settings › Sleep and Health saved "Different on weekends" before D151.
  static func asSavedBefore(_ week: TimeWindow, _ weekend: TimeWindow) -> WeeklySchedule {
    WeeklySchedule(rules: [
      .init(days: Weekday.schoolNights, window: week),
      .init(days: Weekday.weekendNights, window: weekend),
    ])
  }

  /// A block that isn't the night, from 1 am on Fridays and Saturdays: its days are calendar
  /// days, chosen as such, and stay.
  static let late = Block(
    id: BlockID("late"), name: "Late", kind: .other, place: nil,
    schedule: WeeklySchedule(rules: [
      .init(days: [.friday, .saturday], window: TimeWindow(start: time(1), end: time(5)))
    ]),
    apps: Data([3]), appCount: 1)

  /// A schema 12 file, as the build before wrote it, with the night, a held edit to it and
  /// another block.
  static func file(_ schedule: WeeklySchedule, held: WeeklySchedule) throws -> Data {
    var state = setUp()
    state.blocks[0].schedule = schedule
    state.blocks.append(late)
    var edit = state.blocks[0]
    edit.schedule = held
    state.pending[edit.id] = .save(edit)
    var object = try #require(
      try JSONSerialization.jsonObject(with: DuskStore.encoder.encode(state)) as? [String: Any])
    object["schema"] = 12
    object["minReader"] = 4
    return try JSONSerialization.data(withJSONObject: object)
  }

  @Test(arguments: WeekdayNightTests.beds.indices)
  func savedNightsTakeTheirEveningsHours(_ index: Int) throws {
    let (week, weekend) = WeekdayNightTests.beds[index]
    let old = Self.asSavedBefore(week, weekend)
    let swapped = Self.asSavedBefore(weekend, week)
    let reading = DuskStore.reading(try Self.file(old, held: swapped))
    #expect(reading.schema == 12)
    #expect(reading.writable)
    #expect(reading.lost == 0)
    let state = reading.state
    // What setup saves now, and the hours each evening takes from it.
    #expect(state.sleepBlock?.schedule == .nights(week, weekends: weekend))
    #expect(state.pending[BlockID("sleep")]?.block?.schedule == .nights(weekend, weekends: week))
    #expect(state.block(BlockID("late")) == Self.late)
    let sleep = try #require(state.sleepBlock?.schedule)
    WeekdayNightTests.check(sleep, week, weekend)
    // Settings › Sleep reads back the hours that were chosen.
    #expect(sleep.weeknights == week)
    #expect(sleep.weekends == weekend)
    // An older build would read the moved days as evenings and save them back so.
    let after = week.bedAfterMidnight || weekend.bedAfterMidnight
    #expect(state.minReader == (after ? 13 : DuskState.minReader))
    // Rules from before were right only where both beds come before midnight.
    #expect((old == sleep) == !after)
  }

  /// Every night alike, the shipped default, is the same rule whatever its bed: nothing moves.
  @Test func everyNightAlikeStays() throws {
    let window = TimeWindow(start: time(0, 30), end: time(8))
    let state = DuskStore.decode(try Self.file(.everyDay(window), held: .everyDay(usual)))
    #expect(state.sleepBlock?.schedule == .everyDay(window))
    #expect(state.pending[BlockID("sleep")]?.block?.schedule == .everyDay(usual))
    #expect(state.minReader == DuskState.minReader)
  }

  /// A night set to some evenings only, in the editor: a bed after midnight moves a day; one
  /// before it doesn't.
  @Test func someEveningsMoveOnlyAfterMidnight() throws {
    let weekdays = TimeWindow(start: time(0, 15), end: time(7))
    let old = WeeklySchedule(rules: [
      .init(days: [.monday, .tuesday, .wednesday], window: weekdays),
      .init(days: [.sunday], window: usual),
    ])
    let state = DuskStore.decode(try Self.file(old, held: old))
    let rules = try #require(state.sleepBlock?.schedule.rules)
    #expect(rules.map(\.days) == [[.tuesday, .wednesday, .thursday], [.sunday]])
    #expect(rules.map(\.nights) == [[.monday, .tuesday, .wednesday], [.sunday]])
  }

  /// Written at 13, the file isn't moved again when read.
  @Test func aMovedNightIsReadAsItIs() throws {
    let night = WeeklySchedule.nights(
      TimeWindow(start: time(0), end: time(7)), weekends: TimeWindow(start: time(1), end: time(9)))
    var state = setUp()
    state.blocks[0].schedule = night
    state.minReader = state.reader
    let data = try DuskStore.encoder.encode(state)
    #expect(DuskStore.decode(data).sleepBlock?.schedule == night)
    #expect(DuskStore.decode(data).minReader == 13)
  }

  /// A day the decoder can't read doesn't count: six nights and a junk day are some nights, so
  /// they move, and the junk is left for the decoder to drop.
  @Test func aDayThatCantBeReadDoesntCount() throws {
    let window = TimeWindow(start: time(0, 30), end: time(8))
    var object = try #require(
      try JSONSerialization.jsonObject(
        with: Self.file(.everyDay(window), held: .everyDay(usual))) as? [String: Any])
    var blocks = try #require(object["blocks"] as? [[String: Any]])
    var schedule = try #require(blocks[0]["schedule"] as? [String: Any])
    var rules = try #require(schedule["rules"] as? [[String: Any]])
    rules[0]["days"] = [1, 2, 3, 4, 5, 6, 9]
    schedule["rules"] = rules
    blocks[0]["schedule"] = schedule
    object["blocks"] = blocks
    let state = DuskStore.decode(try JSONSerialization.data(withJSONObject: object))
    let rule = try #require(state.sleepBlock?.schedule.rules.first)
    #expect(rule.days == [.tuesday, .wednesday, .thursday, .friday, .saturday, .sunday])
    #expect(rule.nights == Set(Weekday.allCases).subtracting([.sunday]))
  }
}
