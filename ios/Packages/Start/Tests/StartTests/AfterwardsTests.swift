import EarlierFiles
import Foundation
import Promises
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

private func start(_ phone: PretendStart) async -> Started {
  await Starter(phone).start(at: now, in: calendar)
}

private func phone(_ edit: (inout Phone) -> Void) -> PretendStart {
  var made = Phone()
  edit(&made)
  return PretendStart(made)
}

/// Coming back, deleting, a new iPhone, a full disk and a clock that moves.
@Suite struct AfterwardsTests {
  private let hours = UsualHours(every: .init(lock: TimeOfDay(23, 0), unlock: TimeOfDay(7, 0)))
  private let night = NightRecord(
    night: Night(year: 2026, month: 12, day: 20), planned: nil, start: .onTime, end: .onTime,
    version: 1)

  @Test func theNightsComeOverEvenWhenTheRestCannotBeRead() async {
    let night = night
    let pretend = phone {
      $0.earlier = .lost
      $0.nights = [night]
    }
    _ = await start(pretend)
    #expect(pretend.phone.broughtNights == [night])
  }

  @Test func whatWasLostIsSaidUntilItHasBeenSeen() async {
    let pretend = phone { $0.earlier = .lost }
    let starter = Starter(pretend)
    _ = await starter.start(at: now, in: calendar)
    #expect(await starter.start(at: now, in: calendar).off == [.handOver])
    await starter.sawLost()
    #expect(await starter.start(at: now, in: calendar).off.isEmpty)
    #expect(await start(PretendStart(pretend.phone)).off.isEmpty)
  }

  @Test func deletingLetsThePartsGoFirst() async {
    let pretend = PretendStart()
    let starter = Starter(pretend)
    _ = await starter.start(at: now, in: calendar)
    _ = await starter.deleteEverything(at: now, in: calendar)
    let asked = pretend.asked.drop { $0 != "let go" }
    #expect(Array(asked.prefix(2)) == ["let go", "delete"])
    #expect(pretend.asked.filter { $0 == "plan" }.count == 2)
  }

  /// A backup on a new iPhone, whether or not the earlier version's files came with it.
  @Test(arguments: [true, false]) func thisVersionsSettingsWinOverTheEarlierFiles(_ isEarlier: Bool)
    async
  {
    let copy = SettingsCopy(usual: hours, rules: NightRules(), daytime: [], phone: "old")
    let pretend = phone {
      $0.isEarlier = isEarlier
      $0.backup = copy
    }
    _ = await start(pretend)
    #expect(pretend.phone.began == .backup(copy))
    #expect(!pretend.asked.contains("read"))
  }

  @Test func aLockThatLostItsFilesGetsItsTimesBack() async {
    let hours = hours
    let pretend = phone {
      $0.lostItsFiles = true
      $0.backup = SettingsCopy(usual: hours, rules: NightRules(), daytime: [], phone: "this")
    }
    let starter = Starter(pretend)
    _ = await starter.start(at: now, in: calendar)
    _ = await starter.start(at: now, in: calendar)
    #expect(pretend.phone.restored == hours)
    #expect(pretend.phone.began == nil)
    #expect(pretend.asked.filter { $0 == "settings" }.count == 1)
  }

  @Test func whatTheScreensChangeIsKeptForANewPhone() async throws {
    let pretend = PretendStart()
    let starter = Starter(pretend)
    let app = await starter.start(at: now, in: calendar)
    let before = pretend.asked.filter { $0 == "keep" }.count
    _ = await app.lock?.send(.setUsual(hours), at: now)
    // Nobody who taps waits for it, and the app isn't put away without it.
    await starter.settled()
    #expect(pretend.asked.filter { $0 == "keep" }.count == before + 1)
  }

  @Test func aFullDiskTakesNothingOverUntilThereIsRoom() async {
    let full = phone {
      $0.isFull = true
      $0.earlier = .lost
    }
    let app = await start(full)
    #expect(app.off.contains(.lock) && app.off.contains(.handOver))
    #expect(full.phone.began == nil && !full.phone.lost)
    var room = full.phone
    room.isFull = false
    let after = await start(PretendStart(room))
    #expect(after.off == [.handOver])
    #expect(after.lock != nil)
  }

  /// Set back an hour, forward a day, or flown somewhere else between two returns.
  @Test(arguments: [
    (-3_600.0, "America/Toronto"), (86_400, "America/Toronto"), (0, "Asia/Kolkata"),
  ])
  func theClockMayMove(_ by: Double, to zone: String) async throws {
    var there = calendar
    there.timeZone = try #require(TimeZone(identifier: zone))
    let pretend = PretendStart()
    let starter = Starter(pretend)
    _ = await starter.start(at: now, in: calendar)
    let app = await starter.start(at: now.addingTimeInterval(by), in: there)
    #expect(app.off.isEmpty)
    #expect(
      pretend.asked.last { $0.hasPrefix("look") } == "look \(Int(now.timeIntervalSince1970 + by))")
    #expect(pretend.asked.filter { $0 == "read" || $0 == "plan" }.count == 2)
  }

  /// The hours that are on are worked out where the phone is when they come over.
  @Test func whatComesOverGoesByWhereThePhoneIs() async throws {
    var there = calendar
    there.timeZone = try #require(TimeZone(identifier: "Asia/Kolkata"))
    let pretend = PretendStart()
    _ = await Starter(pretend).start(at: now, in: there)
    let expected = PretendStart.earlierApp(isSetUp: true).handOver(at: now, in: there)
    #expect(pretend.phone.began == .earlier(expected))
  }
}
