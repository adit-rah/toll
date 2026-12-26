import Foundation
import Promises
import Testing

@testable import LockRules

/// What the lives once found on the real lock, each in its shortest steps.
struct RealFaultsTests {
  @Test func aLockThatCouldNotBeSavedIsNotCalledOne() throws {
    let mine = try Short()
    mine.at(7, 22)
    mine.phone.canWrite = false
    let result = try #require(mine.wake(.lockNow(from: .app)))
    #expect(!mine.phone.isShut())
    #expect(result.answer?.status.isLocked == false)
    #expect(!mine.widget.isLocked)
  }

  @Test(arguments: [LockCommand.imUp, .unlock(.urgent)])
  func theWaysOutWorkWithAFullDisk(command: LockCommand) throws {
    let mine = try Short()
    mine.use(to: 7, 23, 30)
    mine.use(to: 8, 6, 30)
    mine.phone.canWrite = false
    let result = try #require(mine.wake(command))
    #expect(!mine.phone.isShut())
    #expect(result.answer?.status.isLocked == false)
    #expect(!mine.widget.isLocked)
  }

  @Test func gettingUpWorksWhenTheFileIsGone() throws {
    let mine = try Short()
    mine.use(to: 7, 23, 30)
    mine.use(to: 8, 6, 30)
    mine.phone.saved = .nothing
    mine.phone.hadOne = true
    mine.wake(.imUp)
    #expect(!mine.phone.isShut())
  }

  @Test func afterALostFileAppsStayShutAndAreCalledShut() throws {
    let mine = try Short()
    mine.use(to: 7, 23, 30)
    mine.phone.saved = .nothing
    mine.phone.hadOne = true
    let result = try #require(mine.wake())
    #expect(mine.phone.isShut())
    #expect(mine.widget.isLocked)
    #expect(result.status.isLocked)
    // Nothing knows which apps to lock again, so none are opened for a while.
    let asked = try #require(mine.wake(.unlock(.fiveMinutes)))
    guard case .refused(.readOnly, _) = asked.answer else {
      Issue.record("\(String(describing: asked.answer))")
      return
    }
    mine.use(to: 7, 23, 45)
    #expect(mine.phone.isShut())
  }

  @Test(arguments: [LockCommand.unlock(.urgent), .imUp])
  func aDamagedFileDoesNotStop(command: LockCommand) throws {
    let mine = try Short()
    mine.use(to: 7, 23, 30)
    mine.use(to: 8, 6, 30)
    mine.phone.data = Data("{".utf8)
    let result = mine.wake(command)
    #expect(result != nil)
    #expect(!mine.phone.isShut())
    #expect(!mine.widget.isLocked)
  }
}

/// One phone, set up at 2 pm to lock 11 pm to 7 am.
private final class Short {
  let phone: FakePhone
  private(set) var now = Date.distantPast

  init() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Toronto"))
    phone = FakePhone(calendar)
    at(7, 14)
    let run = LockRun(phone, in: phone.calendar)
    run.begin(with: LockStart(usual: nil, apps: AppChoice()), id: UUID(), at: now)
    wake(.choose(AppChoice(data: Data([1]), count: 6)))
    wake(.setUsual(.init(every: .init(lock: .init(23), unlock: .init(7)))))
  }

  private func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
    let parts = DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)
    return phone.calendar.date(from: parts) ?? .distantPast
  }
  func at(_ day: Int, _ hour: Int, _ minute: Int = 0) { now = date(day, hour, minute) }

  @discardableResult
  func wake(_ ask: LockCommand? = nil, _ wake: LockWake = .app) -> LockResult? {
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

  /// What a widget would show.
  var widget: LockStatus { LockRun(phone, in: phone.calendar).status(at: now) }
}
