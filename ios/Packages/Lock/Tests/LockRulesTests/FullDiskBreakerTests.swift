import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// The disk is full, the night is on, and a daytime lock starts or ends. Each touches only its own
/// shield, and what isn't clear opens.
struct FullDiskBreakerTests {
  static let night = AppChoice(data: Data([1]), count: 6)
  static let own = AppChoice(data: Data([9]), count: 1)

  /// 11:10 pm to 7 am, with a daytime lock at these hours, and at this time with a full disk.
  func full(
    _ from: TimeOfDay, _ to: TimeOfDay, own: Bool = true, at hour: Int, _ minute: Int = 0
  ) throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(Self.night))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    let id = UUID()
    lived.send(
      .saveDaytime(DaytimeLock(id: id, name: "", weekdays: Set(1...7), from: from, to: to)))
    if own { lived.send(.choose(Self.own, for: id)) }
    lived.use(to: try lived.date(8, hour, minute))
    #expect(lived.isShut)
    lived.phone.canWrite = false
    return (lived, try #require(lived.phone as? MadeUpIPhone))
  }

  /// In use until then, with the page and the phone the same at every minute.
  func use(_ lived: Lived, to end: Date) {
    while lived.now < end {
      lived.use(to: lived.now + 60)
      if let wrong = lived.broken() {
        Issue.record("\(lived.now): \(wrong)")
        return
      }
    }
  }

  @Test(arguments: [true, false]) func aDaytimeLockStarts(own: Bool) throws {
    let (lived, phone) = try full(.init(2), .init(4), own: own, at: 1)
    use(lived, to: try lived.date(8, 6, 59))
    #expect(phone.shut.contains(Self.night), "the night opened")
    use(lived, to: try lived.date(8, 9))
    #expect(!lived.isShut)
  }

  @Test(arguments: [true, false]) func aDaytimeLockEnds(own: Bool) throws {
    let (lived, phone) = try full(.init(0, 30), .init(3), own: own, at: 1)
    #expect(phone.shut.count == (own ? 2 : 1))
    use(lived, to: try lived.date(8, 3, 1))
    #expect(phone.shut == [Self.night], "\(phone.shut.count) shields")
    use(lived, to: try lived.date(8, 6, 59))
    #expect(phone.shut == [Self.night])
    use(lived, to: try lived.date(8, 9))
    #expect(!lived.isShut)
  }

  /// The night ends first. Its apps open on time, whatever becomes of the other.
  @Test(arguments: [true, false]) func theNightEndsFirst(own: Bool) throws {
    let (lived, phone) = try full(.init(6), .init(9), own: own, at: 6, 30)
    use(lived, to: try lived.date(8, 7, 1))
    #expect(!phone.shut.contains(Self.night) || !own)
    use(lived, to: try lived.date(8, 9, 1))
    #expect(!lived.isShut)
  }

  /// The file says "locked", and they opened everything since. Nothing shuts it again without a file.
  @Test(arguments: [2, 0]) func whatWasOpenedStaysOpen(from: Int) throws {
    let (lived, _) = try full(.init(from), .init(4), at: 1)
    #expect(lived.send(.unlock(.urgent))?.refusal == nil && !lived.isShut)
    while lived.now < (try lived.date(8, 7)) {
      lived.use(to: lived.now + 60)
      #expect(!lived.isShut)
      if lived.isShut { return }
    }
  }

  /// iPhone lost its timers and takes no new ones, so nothing would open the night.
  @Test(arguments: [2, 0]) func withNoTimerItOpens(from: Int) throws {
    let (lived, phone) = try full(.init(from), .init(4), at: 1)
    phone.timers = [:]
    phone.refuses = { _ in true }
    lived.now = try lived.date(8, from == 2 ? 2 : 4)
    lived.ask(nil, .tap)
    #expect(!lived.isShut)
  }

  @Test(arguments: [2, 0]) func withRoomAgainEverythingAgrees(from: Int) throws {
    let (lived, phone) = try full(.init(from), .init(4), at: 1)
    use(lived, to: try lived.date(8, 3))
    phone.canWrite = true
    lived.ask(nil)
    use(lived, to: try lived.date(8, 5))
    #expect(phone.shut == [Self.night])
    use(lived, to: try lived.date(8, 7))
    #expect(!lived.isShut)
  }

  /// Stopped after any step of the look at the start or the end, it still opens in the morning.
  @Test(arguments: [2, 0]) func stoppedAnywhereItOpensInTheMorning(from: Int) throws {
    for steps in 0..<40 {
      let (lived, phone) = try full(.init(from), .init(4), at: 1)
      lived.use(to: try lived.date(8, from == 2 ? 1 : 3, 59))
      phone.steps = steps
      lived.now += 60
      lived.hear()
      phone.steps = nil
      lived.use(to: try lived.date(8, 7))
      #expect(!lived.isShut, "\(steps) steps")
    }
  }

  /// It opened when a look couldn't be saved. Then there's room, and iPhone has forgotten every timer. A
  /// timer's call that finds none changes nothing, and says so. The next look locks.
  @Test func aLookThatChangesNothingSaysWhatThePhoneDoes() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    #expect(lived.isShut)
    lived.phone.canWrite = false
    lived.send(.unlock(.urgent))
    #expect(!lived.isShut)
    lived.phone.canWrite = true
    lived.phone.timers = [:]
    lived.now += 1200
    let result = lived.run.wake(
      .timer("night.2310-0700", isStart: false), id: UUID(), at: lived.now)
    #expect(!lived.isShut && result?.status.isLocked == false)
    #expect(lived.phone.answer == nil)
    lived.ask(nil)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// Access is taken away and nothing has looked since.
  @Test func withoutAccessAPageDoesntBlameTheFiles() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 23, 30))
    lived.phone.access = .off
    #expect(lived.status.state == .broken(.accessOff))
  }

  @Test func withoutAccessAPageInTheDayDoesntPromiseALock() throws {
    let lived = try Lived.setUp()
    lived.phone.access = .off
    #expect(lived.status.state == .broken(.accessOff))
  }
}
