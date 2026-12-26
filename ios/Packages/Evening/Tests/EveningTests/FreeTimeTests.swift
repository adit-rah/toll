import Foundation
import PlanEngine
import Promises
import StandIns
import Synchronization
import Testing

@testable import Evening

/// Free time on the real plan's nights.
struct FreeTimeTests {
  static let zone = "America/New_York"
  static var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    return calendar
  }
  /// The last is the night the clocks go forward there, and the one before it.
  static let nights = [
    Night(year: 2027, month: 1, day: 5), Night(year: 2027, month: 12, day: 31),
    Night(year: 2027, month: 3, day: 13), Night(year: 2027, month: 11, day: 6),
  ]

  static func at(_ night: Night, _ hour: Int, _ minute: Int = 0) -> Date {
    night.date(at: .init(hour, minute), in: calendar) ?? .distantPast
  }

  static func planner(lock: TimeOfDay, free: (TimeOfDay, TimeOfDay)? = nil, on night: Night) async
    -> Planner
  {
    let calendar = calendar
    let planner = Planner(
      store: Store(), lock: StandInLock(People.losesTrack), calendar: { calendar })
    let start = at(night.adding(-3, in: calendar), 13)
    let hours = UsualHours(every: .init(lock: lock, unlock: lock.adding(8 * 60)))
    _ = await planner.send(.lockTimes(hours), at: start)
    _ = await planner.send(.add(.freeTime), at: start)
    if let free {
      _ = await planner.send(.setLine(.freeTime, free.0, ends: free.1), at: start)
    }
    return planner
  }

  static func snapshot(_ planner: Planner, at now: Date, lock locks: TimeOfDay = .init(23, 10))
    -> Snapshot
  {
    let calendar = calendar
    var snapshot = Snapshot.standIn(People.losesTrack)
    snapshot.now = now
    snapshot.calendar = calendar
    snapshot.lock = LockStatus(.open, span: nil, apps: 6, unlocksLeft: 3, version: 1)
    snapshot.usual = UsualHours(every: .init(lock: locks, unlock: locks.adding(8 * 60)))
    // As the app has it: the night that's on until it unlocks, then the evening ahead.
    snapshot.planState = planner.plan(at: now).map(PlanState.here) ?? .notMade
    snapshot.tonight = planner.tonight(
      Snapshot.tonightsNight(at: now, usual: snapshot.usual, calendar: calendar))
    snapshot.situation = []
    return snapshot
  }

  @Test(arguments: [TimeOfDay(23, 10), .init(0, 20), .init(2, 30), .init(3, 10)], nights)
  func itEndsBeforeTheLockWhateverHourThatIs(_ lock: TimeOfDay, _ night: Night) async throws {
    let planner = await Self.planner(lock: lock, on: night)
    let locks = Self.at(night, lock.hour, lock.minute)
    let snapshot = Self.snapshot(planner, at: locks.addingTimeInterval(-3600), lock: lock)
    let free = try #require(FreeTime.tonight(snapshot, EveningKept()))
    #expect(free.start < free.end)
    #expect(free.end <= locks)
    #expect(locks.timeIntervalSince(free.start) <= 5 * 3600)
    var kept = EveningKept()
    // Added until nothing more is offered.
    var during = snapshot
    during.now = free.start
    while let most = FreeTime.offered(during, kept).last {
      let did1 = kept.apply(.addFreeTime(minutes: most), during)
      #expect(did1)
    }
    let longest = try #require(FreeTime.tonight(during, kept))
    #expect(longest.end <= locks)
    #expect(locks.timeIntervalSince(longest.end) < 10 * 60)
    let did2 = kept.apply(.addFreeTime(minutes: 10), during)
    #expect(!did2)
  }

  @Test func someoneWhoLocksAtHalfTwoChoosesAcrossMidnight() async throws {
    let night = Self.nights[0]
    let planner = await Self.planner(
      lock: .init(2, 30), free: (.init(23, 40), .init(0, 40)), on: night)
    let snapshot = Self.snapshot(planner, at: Self.at(night, 23, 50), lock: .init(2, 30))
    let free = try #require(FreeTime.tonight(snapshot, EveningKept()))
    #expect(free.start == Self.at(night, 23, 40))
    #expect(free.end == Self.at(night, 0, 40))
    #expect(FreeTime.offered(snapshot, EveningKept()) == [10, 20, 30])
  }

  @Test func addingAndEndingHoldForThatNightOnly() async throws {
    let night = Self.nights[0]
    let planner = await Self.planner(
      lock: .init(23, 10), free: (.init(21, 30), .init(22, 30)), on: night)
    var now = Self.snapshot(planner, at: Self.at(night, 22))
    var kept = EveningKept()
    let did3 = kept.apply(.addFreeTime(minutes: 30), now)
    #expect(did3)
    #expect(FreeTime.tonight(now, kept)?.end == Self.at(night, 23))
    #expect(FreeTime.offered(now, kept) == [10])
    let did4 = kept.apply(.endFreeTime, now)
    #expect(did4)
    #expect(FreeTime.tonight(now, kept)?.end == now.now)
    #expect(FreeTime.offered(now, kept) == [])
    now = Self.snapshot(planner, at: Self.at(night.adding(1, in: Self.calendar), 22))
    #expect(FreeTime.tonight(now, kept)?.duration == 3600)
  }

  @Test func lockingEarlyEndsIt() async {
    let night = Self.nights[0]
    let planner = await Self.planner(
      lock: .init(23, 10), free: (.init(21, 30), .init(22, 30)), on: night)
    var now = Self.snapshot(planner, at: Self.at(night, 22))
    let since = Self.at(night, 21, 50)
    now.lock = LockStatus(
      .locked(.init(since: since, early: true)), span: nil, apps: 6, unlocksLeft: 3, version: 1)
    #expect(FreeTime.tonight(now, EveningKept())?.end == since)
    #expect(FreeTime.offered(now, EveningKept()) == [])
  }

  @Test func itIsAskedOnceTheNextMorning() async throws {
    let night = Self.nights[0]
    let planner = await Self.planner(
      lock: .init(23, 10), free: (.init(21, 30), .init(22, 30)), on: night)
    var kept = EveningKept()
    let evening = Self.snapshot(planner, at: Self.at(night, 22, 45))
    #expect(FreeTime.toAskAbout(evening, kept) == nil)
    let morning = Self.snapshot(planner, at: Self.at(night, 8))
    let asked = try #require(FreeTime.toAskAbout(morning, kept))
    #expect(asked.start == Self.at(night, 21, 30))
    let afternoon = Self.snapshot(planner, at: Self.at(night.adding(1, in: Self.calendar), 13))
    #expect(FreeTime.toAskAbout(afternoon, kept) == nil)
    let did5 = kept.apply(.freeTimeWas(wellSpent: false), morning)
    #expect(did5)
    #expect(FreeTime.toAskAbout(morning, kept) == nil)
    // "Change my answer" replaces it, and nothing is counted twice.
    let did6 = kept.apply(.freeTimeWas(wellSpent: true), morning)
    #expect(did6)
    #expect(kept.spent.map(\.well) == [true])
    var never = EveningKept()
    let did7 = never.apply(.stopAskingAboutFreeTime, morning)
    #expect(did7)
    #expect(FreeTime.toAskAbout(morning, never) == nil)
    // The switch in Settings asks again.
    let did8 = never.apply(.askAboutFreeTime(true), morning)
    #expect(did8)
    #expect(never == EveningKept())
  }

  @Test func freeTimeAfterMidnightIsAskedAboutThatSameMorning() async throws {
    let night = Self.nights[0]
    let planner = await Self.planner(
      lock: .init(2, 30), free: (.init(0, 10), .init(1, 10)), on: night)
    let late = Self.snapshot(planner, at: Self.at(night, 1, 30), lock: .init(2, 30))
    #expect(FreeTime.toAskAbout(late, .init()) == nil)
    let morning = Self.snapshot(planner, at: Self.at(night, 11), lock: .init(2, 30))
    #expect(FreeTime.toAskAbout(morning, .init()) != nil)
  }

  @Test func someoneTheAppSuggestsNothingToIsNotAsked() async {
    let night = Self.nights[0]
    let planner = await Self.planner(
      lock: .init(23, 10), free: (.init(21, 30), .init(22, 30)), on: night)
    var morning = Self.snapshot(planner, at: Self.at(night, 8))
    for situation: Situation in [.justTheLock, .shifts, .newBaby, .hardTime, .ill, .away] {
      morning.situation = situation
      #expect(FreeTime.toAskAbout(morning, EveningKept()) == nil, "\(situation.rawValue)")
    }
    morning.situation = .troubleSleeping
    #expect(FreeTime.toAskAbout(morning, EveningKept()) != nil)
  }

  @Test func theFileKeepsItAndOneThatCannotBeReadIsNotWrittenOver() async throws {
    let night = Self.nights[0]
    let planner = await Self.planner(
      lock: .init(23, 10), free: (.init(21, 30), .init(22, 30)), on: night)
    let now = Self.snapshot(planner, at: Self.at(night, 22))
    let folder = FileManager.default.temporaryDirectory.appending(path: "evening-\(UUID())")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let evening = try #require(Evening(.evening, in: folder, reminders: Book()))
    let added = await evening.carryOut(.addFreeTime(minutes: 10), now)
    #expect(added)
    var read = now
    evening.fill(&read)
    #expect(read.freeTime?.end == Self.at(night, 22, 40))

    let file = folder.appending(path: EveningKept.file)
    let newer = Data(#"{"schema":9,"value":{}}"#.utf8)
    try newer.write(to: file)
    let again = await evening.carryOut(.addFreeTime(minutes: 10), now)
    #expect(!again)
    #expect(try Data(contentsOf: file) == newer)
  }
}

/// The plan's file, held in memory.
private final class Store: PlanStore {
  private let kept = Mutex(PlanStored.nothing)
  func read() -> PlanStored { kept.withLock { $0 } }
  func write(_ data: Data) { kept.withLock { $0 = .data(data) } }
  func delete() { kept.withLock { $0 = .nothing } }
}
