import Foundation
import PlanEngineDevice
import Promises
import Testing

@testable import PlanEngine

struct MissingAndWrong {
  @Test func nothingKnownSaysSo() {
    let world = World()
    let now = world.at(0, 12)
    #expect(world.planner.plan(at: now) == nil)
    #expect(world.planner.tonight(world.night(0)) == nil)
    #expect(world.planner.offer(at: now) == nil)
    #expect(world.planner.holdingStill(at: now) == .notEnoughNights)
    let facts = world.planner.facts(at: now)
    #expect(facts[.asleep]?.value == nil)
    #expect(facts[.awake]?.value == nil)
    #expect(facts[.lastNightMinutes]?.value == nil)
    #expect(world.planner.questions(at: now).first == .times)
  }

  /// A locked phone gives nothing back, which mustn't look like the nights were deleted.
  @Test func anEmptyReadForgetsNothing() async {
    let world = World()
    _ = await world.setUp()
    world.planner.read(nights: [], at: world.at(0, 15))
    #expect(world.planner.facts(at: world.at(0, 15))[.asleep]?.value != nil)
  }

  @Test func impossibleNightsAreLeftOut() async {
    let world = World()
    var nights = await world.setUp()
    let now = world.at(0, 15)
    let usual = world.planner.facts(at: now)[.asleep]?.value
    let start = world.at(-3, 1)
    nights += [
      SleepDay(asleep: start, wake: start, zone: "America/Toronto"),
      SleepDay(asleep: start, wake: start.addingTimeInterval(-9999), zone: "America/Toronto"),
      SleepDay(asleep: start, wake: start.addingTimeInterval(30 * 3600), zone: "no/where"),
      SleepDay(asleep: world.at(5, 1), wake: world.at(5, 9), zone: "America/Toronto"),
    ]
    world.planner.read(nights: nights, at: now)
    #expect(world.planner.facts(at: now)[.asleep]?.value == usual)
  }

  @Test func theOrderTheyArriveInDoesNotMatter() async {
    let one = World()
    let two = World()
    let nights = await one.setUp()
    _ = await two.setUp()
    one.planner.read(nights: nights, at: one.at(0, 15))
    two.planner.read(nights: nights.reversed(), at: two.at(0, 15))
    #expect(one.planner.plan(at: one.at(0, 16)) == two.planner.plan(at: two.at(0, 16)))
  }

  @Test func wildlyNoisyNightsGiveNoUsualTime() {
    let world = World()
    let nights = (-28..<0).map {
      world.sleep($0, .init(minutes: $0 * 437), .init(minutes: $0 * 437 + 420))
    }
    world.planner.read(nights: nights, at: world.at(0, 12))
    #expect(world.planner.facts(at: world.at(0, 12))[.asleep]?.value == nil)
    #expect(world.planner.plan(at: world.at(0, 12)) == nil)
  }
}

struct Clocks {
  /// Toronto's clocks go forward early on Sunday March 14, 2027 and back on November 7.
  @Test(arguments: [(3, 13, 7.0), (11, 6, 9.0)])
  func theNightIsAnHourShorterOrLonger(_ month: Int, _ day: Int, _ hours: Double) throws {
    let world = World(
      lock: FakeLock(UsualHours(every: .init(lock: .init(23), unlock: .init(7)))),
      first: Night(year: 2027, month: month, day: day))
    let tonight = try #require(world.planner.tonight(world.night(0)))
    let lock = try #require(tonight.lines.first { $0.line.kind == .lock }).at
    let unlock = try #require(tonight.lines.first { $0.line.kind == .unlock }).at
    #expect(unlock.timeIntervalSince(lock) == hours * 3600)
    #expect(TimeOfDay(of: unlock, in: world.calendar) == .init(7))
  }

  /// A lock at 2:30 am, which one night a year doesn't exist and another happens twice.
  @Test(arguments: [(3, 13), (11, 6)])
  func aLockAfterMidnightStillHasItsMorning(_ month: Int, _ day: Int) throws {
    let world = World(
      lock: FakeLock(UsualHours(every: .init(lock: .init(2, 30), unlock: .init(10)))),
      first: Night(year: 2027, month: month, day: day))
    let tonight = try #require(world.planner.tonight(world.night(0)))
    let lock = try #require(tonight.lines.first { $0.line.kind == .lock }).at
    let unlock = try #require(tonight.lines.first { $0.line.kind == .unlock }).at
    #expect(lock < unlock)
    #expect(TimeOfDay(of: unlock, in: world.calendar) == .init(10))
  }
}

struct Saved {
  @Test func aFileThatCannotBeReadIsNeverWrittenOver() async {
    for stored in [PlanStored.unreadable, .data(Data("not a plan".utf8))] {
      let world = World(store: FakeStore(stored))
      world.planner.read(
        nights: (-28..<0).map { world.sleep($0, .init(23), .init(7)) }, at: world.at(0, 12))
      #expect(await world.tell(.start, "yes", at: world.at(0, 12)) == .notApplied(.readOnly))
      #expect(world.store.read() == stored)
      #expect(world.lockTime == nil)
      #expect(!world.planner.canRead())
    }
  }

  @Test func aFileIsReadAsSoonAsItOpens() {
    let store = FakeStore(.unreadable)
    let world = World(store: store)
    #expect(!world.planner.canRead())
    store.write(Data(#"{"waits":{},"moves":{}}"#.utf8))
    #expect(world.planner.canRead())
  }

  @Test func aNewerVersionsFileIsNeverWrittenOver() async {
    let stored = PlanStored.data(Data(#"{"schema":2}"#.utf8))
    let world = World(store: FakeStore(stored))
    _ = await world.planner.send(.startOver, at: world.at(0, 12))
    _ = await world.planner.send(.forgetEverything, at: world.at(0, 12))
    #expect(world.store.read() == stored)
  }

  @Test func whatWasSavedIsReadBack() async {
    let world = World()
    _ = await world.setUp(keepsUp: [.losesTrack])
    let again = World(lock: world.lock, store: world.store)
    let now = world.at(0, 16)
    #expect(again.planner.plan(at: now) == world.planner.plan(at: now))
    #expect(again.planner.history() == world.planner.history())
  }

  @Test func anOlderFileWithLessInItStillReads() {
    let world = World(store: FakeStore(.data(Data(#"{"waits":{},"moves":{}}"#.utf8))))
    #expect(world.planner.writable)
  }

  @Test func theFileInAFolder() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("plan-test-files")
    try? FileManager.default.removeItem(at: folder)
    let file = PlanEngineDevice.PlanFile(folder: folder)
    #expect(file.read() == .nothing)
    file.write(Data("x".utf8))
    #expect(file.read() == .data(Data("x".utf8)))
    try? FileManager.default.removeItem(at: folder)
  }
}
