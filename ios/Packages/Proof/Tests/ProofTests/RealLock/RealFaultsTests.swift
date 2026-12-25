import Foundation
import Promises
import Testing

@testable import LockRules

/// What the lives found on the real lock, each in its shortest steps. When one is mended its
/// `withKnownIssue` fails, and comes off.
struct RealFaultsTests {
  @Test func aLockThatCouldNotBeSavedIsNotCalledOne() throws {
    let mine = try Short()
    mine.at(7, 22)
    mine.phone.canWrite = false
    let result = try #require(mine.wake(.command(.lockNow(from: .app))))
    #expect(!mine.phone.isShut())
    withKnownIssue("The refusal's status says locked while apps are open") {
      #expect(mine.says(result)?.isLocked == false)
    }
  }

  @Test func gettingUpWorksWithAFullDisk() throws {
    let mine = try Short()
    mine.use(to: 7, 23, 30)
    mine.use(to: 8, 6, 30)
    mine.phone.canWrite = false
    let result = try #require(mine.wake(.command(.imUp)))
    withKnownIssue("Refused: apps stay shut, and the refusal's status says open") {
      #expect(!mine.phone.isShut())
      #expect(mine.says(result)?.isLocked == mine.phone.isShut())
    }
  }

  @Test func itsUrgentWorksWithAFullDisk() throws {
    let mine = try Short()
    mine.use(to: 7, 23, 30)
    mine.phone.canWrite = false
    mine.wake(.command(.unlock(.urgent)))
    #expect(!mine.phone.isShut())
  }

  @Test func gettingUpWorksWhenTheFileIsGone() throws {
    let mine = try Short()
    mine.use(to: 7, 23, 30)
    mine.use(to: 8, 6, 30)
    mine.phone.saved = .nothing
    mine.phone.hadOne = true
    mine.wake(.command(.imUp))
    #expect(!mine.phone.isShut())
  }

  @Test func fiveMinutesAfterTheFileIsLostLocksAgain() throws {
    let mine = try Short()
    mine.use(to: 7, 23, 30)
    mine.phone.saved = .nothing
    mine.phone.hadOne = true
    let result = try #require(mine.wake())
    #expect(mine.phone.isShut())
    withKnownIssue("Apps are shut and the status says they aren't set up") {
      #expect(mine.says(result)?.isLocked == true)
    }
    mine.wake(.command(.unlock(.fiveMinutes)))
    mine.use(to: 7, 23, 45)
    withKnownIssue("Apps stay open after the 5 minutes") {
      #expect(mine.phone.isShut())
    }
  }

  @Test(arguments: [LockCommand.unlock(.urgent), .imUp])
  func aDamagedFileDoesNotStop(command: LockCommand) throws {
    let mine = try Short()
    mine.use(to: 7, 23, 30)
    mine.use(to: 8, 6, 30)
    mine.phone.data = Data("{".utf8)
    let result = mine.wake(.command(command))
    withKnownIssue("Nothing is answered, so the person is told nothing and stays locked") {
      #expect(result != nil && !mine.phone.isShut())
    }
  }
}

/// One phone, set up at 2 pm to lock 11 pm to 7 am.
private final class Short {
  let phone: FakePhone
  private var now = Date.distantPast

  init() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Toronto"))
    phone = FakePhone(calendar)
    at(7, 14)
    wake(.choose(AppChoice(data: Data([1]), count: 6)))
    wake(.command(.setUsual(.init(every: .init(lock: .init(23), unlock: .init(7))))))
  }

  private func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
    let parts = DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)
    return phone.calendar.date(from: parts) ?? .distantPast
  }
  func at(_ day: Int, _ hour: Int, _ minute: Int = 0) { now = date(day, hour, minute) }

  @discardableResult
  func wake(_ ask: LockAsk? = nil, _ wake: LockWake = .app) -> LockResult? {
    LockRun(phone, in: phone.calendar).wake(wake, ask, id: UUID(), at: now)
  }

  /// In use until then, so every timer is heard.
  func use(to day: Int, _ hour: Int, _ minute: Int = 0) {
    let end = date(day, hour, minute)
    while now < end {
      now = min(end, now + 60)
      for _ in 0..<10 {
        let calls = phone.calls(at: now)
        if calls.isEmpty { break }
        for call in calls { wake(nil, call) }
      }
    }
  }

  func says(_ result: LockResult) -> LockStatus? {
    result.book.status(at: now, in: phone.calendar)
  }
}
