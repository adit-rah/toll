import Foundation
import Promises
import Testing

@testable import LockRules

/// The watch over the real lock is shown what a wrong lock would do, to see that it says so.
struct RealWatchTests {
  @Test func aLockThatOpensForNoReasonIsCaught() throws {
    var night = try Night11()
    night.phone.set([])
    #expect(night.sees(.open).contains { $0.hasPrefix("opened early") })
  }

  @Test(arguments: [LockState.Fault.filesUnusable, .timersRefused, .accessOff, .appsGone])
  func aFaultSaidWhenThereIsNoneIsCaught(fault: LockState.Fault) throws {
    var night = try Night11()
    night.phone.set([])
    let found = night.sees(.broken(fault))
    #expect(found.contains { $0.hasPrefix("says a fault there isn't") })
    #expect(found.contains { $0.hasPrefix("opened early") })
  }

  @Test func aFaultThatIsNotSaidIsCaught() throws {
    var night = try Night11()
    night.phone.access = .off
    #expect(night.sees(.open).contains { $0.hasPrefix("access off isn't said") })
  }

  @Test func aDaytimeLockNothingWillOpenIsCaught() throws {
    var night = try Night11()
    let found = night.seesByDay(for: 1800)
    #expect(found.contains { $0.hasPrefix("a daytime lock with no timer to open") })
  }

  @Test func aDaytimeLockStillShutPastItsEndIsCaught() throws {
    var night = try Night11()
    let found = night.seesByDay(for: -600)
    #expect(found.contains { $0.hasPrefix("a daytime lock past its end") })
  }

  @Test func aLockOnlyTheWrongClockBeganMayOpenOnceTheClockIsRight() throws {
    var night = try Night11()
    night.clockIsRight(opensIn: nil)
    night.phone.set([])
    #expect(night.sees(.open).allSatisfy { !$0.hasPrefix("opened early") })
  }

  @Test func aLockOnlyTheWrongClockBeganStillShutIsCaught() throws {
    var night = try Night11()
    night.clockIsRight(opensIn: nil)
    #expect(night.sees(night.state).contains { $0.hasPrefix("shut longer than planned") })
  }

  @Test func theWrongClocksEndInTheNightTheyChoseIsCaught() throws {
    var night = try Night11()
    night.clockIsRight(opensIn: 9 * 3600)
    #expect(night.sees(night.state).contains { $0.hasPrefix("not the end they chose") })
  }

  @Test func openingInTheNightTheyChoseIsCaughtWhateverClockBeganIt() throws {
    var night = try Night11()
    night.clockIsRight(opensIn: 3600)
    night.phone.set([])
    #expect(night.sees(.open).contains { $0.hasPrefix("opened early") })
  }

  @Test func openingWithAFullDiskAndSayingSoIsRight() throws {
    var night = try Night11()
    night.phone.canWrite = false
    night.phone.set([])
    #expect(night.sees(.broken(.filesUnusable)) == [])
  }
}

/// A phone the real lock has shut at 11:30 pm, watched.
private struct Night11 {
  let phone: FakePhone
  var watch = RealWatch()
  private var result: LockResult
  private let now: Date

  init() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Toronto"))
    phone = FakePhone(calendar)
    func at(_ hour: Int, _ minute: Int = 0) throws -> Date {
      let parts = DateComponents(year: 2026, month: 12, day: 7, hour: hour, minute: minute)
      return try #require(calendar.date(from: parts))
    }
    let run = LockRun(phone, in: calendar)
    run.begin(with: LockStart(usual: nil, apps: AppChoice()), id: UUID(), at: try at(14))
    run.wake(.app, .choose(AppChoice(data: Data([1]), count: 6)), id: UUID(), at: try at(14))
    let hours = UsualHours(every: .init(lock: .init(23), unlock: .init(7)))
    run.wake(.app, .setUsual(hours), id: UUID(), at: try at(14))
    now = try at(23, 30)
    result = try #require(run.wake(.app, id: UUID(), at: now))
    #expect(phone.isShut())
    judge()
    #expect(watch.faults.isEmpty)
  }

  private mutating func judge() {
    watch.judge(
      phone, result, nil, .init(wasShut: true), wake: .app,
      real: now.timeIntervalSinceReferenceDate, wall: now)
  }

  var state: LockState { result.status.state }

  mutating func clockIsRight(opensIn seconds: Double?) {
    let real = now.timeIntervalSinceReferenceDate
    watch.onlyTheWrongClockBeganIt(opens: seconds.map { real + $0 }, real: real)
  }

  /// What the watch finds when the lock says this, with the phone as it is now.
  mutating func sees(_ state: LockState) -> [String] {
    let was = result.status
    result.status = LockStatus(
      state, span: was.span, apps: was.apps, unlocksLeft: was.unlocksLeft, version: was.version)
    judge()
    return watch.faults.map(\.kind)
  }

  /// The same, with a daytime lock beside it that no timer is for.
  mutating func seesByDay(for seconds: TimeInterval) -> [String] {
    let was = result.status
    let day = DaytimeOn(id: UUID(), name: "", until: now + seconds + 7)
    result.status = LockStatus(
      was.state, span: was.span, apps: was.apps, unlocksLeft: was.unlocksLeft,
      version: was.version, daytime: [day])
    judge()
    return watch.faults.map(\.kind)
  }
}
