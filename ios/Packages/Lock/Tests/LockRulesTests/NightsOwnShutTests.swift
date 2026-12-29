import Foundation
import Promises
import StandIns
import Testing

@testable import LockRules

/// What the night counts and claims when its lock isn't the one holding apps.
struct NightsOwnShutTests {
  private func oneAM() throws -> Lived {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    return lived
  }

  @Test func nothingIsOnWithAccessOff() throws {
    let lived = try oneAM()
    lived.phone.access = .off
    lived.ask(nil, .app)
    #expect(!lived.isShut && lived.status.state == .broken(.accessOff))
    #expect(lived.status.isNightsOwn != true)
  }

  @Test func nothingIsOnWithItsAppsGone() throws {
    let lived = try oneAM()
    lived.phone.appsReadable = false
    lived.ask(nil, .app)
    #expect(!lived.isShut && lived.status.state == .broken(.appsGone))
    #expect(lived.status.isNightsOwn != true)
  }

  /// An unlock from a daytime lock at 11:09 pm, locked again after the night began at 11:10.
  @Test func aNightNeverHasLessThanNoUnlocks() throws {
    let lived = try Lived.setUp()
    lived.send(
      .saveDaytime(
        DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: .init(21), to: .init(23, 30)))
    )
    lived.use(to: try lived.date(7, 23, 9))
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 90)
    #expect(lived.send(.lockAgain)?.refusal == nil)
    lived.use(to: try lived.date(8, 7, 5))
    #expect(try #require(lived.book.nights.last).unlocks == 0)
    #expect(lived.status.unlocksLeft == 3, "given back all the same")
  }

  /// One that began in the night is still given back.
  @Test func anUnlockOfTheNightIsGivenBack() throws {
    let lived = try oneAM()
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 90)
    #expect(lived.book.note?.unlocks == 1)
    #expect(lived.send(.lockAgain)?.refusal == nil && lived.book.note?.unlocks == 0)
  }

  /// Some were written down that way.
  @Test func aNightSavedWithLessThanNoneHasNone() throws {
    let night = NightRecord(
      night: Night(year: 2026, month: 12, day: 7), planned: nil, start: .late(minutes: 3),
      end: .imUp, unlocks: 41, urgent: 1, version: 4, from: .widget, unlockedAt: [Date()],
      firstUse: Date(), whyNotDue: .away, sameOne: 2)
    let whole = try JSONEncoder().encode(night)
    #expect(try JSONDecoder().decode(NightRecord.self, from: whole) == night)
    let text = String(decoding: whole, as: UTF8.self)
    let less = Data(text.replacing("\"unlocks\":41", with: "\"unlocks\":-1").utf8)
    #expect(less != whole)
    #expect(try JSONDecoder().decode(NightRecord.self, from: less).unlocks == 0)
  }

  /// The stand-in has no apps or access to lose. A page is shown them by name.
  @Test(arguments: [LockState.Fault.accessOff, .appsGone])
  func theStandInSaysTheSame(fault: LockState.Fault) throws {
    let standIn = StandInLock(People.losesTrack)
    standIn.pretend(.broken(fault))
    #expect(standIn.status(at: try oneAM().now).isNightsOwn == false)
  }

  @Test func onlyTheDaytimeLockHoldsWhenTheNightsAppsAreGone() throws {
    let lived = try Lived.setUp()
    let id = UUID()
    lived.send(
      .saveDaytime(
        DaytimeLock(id: id, name: "", weekdays: Set(1...7), from: .init(21), to: .init(9))))
    lived.send(.choose(AppChoice(data: Data([7]), count: 1), for: id))
    lived.use(to: try lived.date(8, 1))
    #expect(lived.status.isNightsOwn == true)
    lived.phone.appsReadable = false
    lived.ask(nil, .app)
    #expect(lived.isShut && lived.status.isLocked && lived.status.isNightsOwn == false)
  }
}
