import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// The last way out, met halfway by a look, a clock that was wrong, or a list of timers that's empty.
struct WayOutBreakerTests {
  private func locked() throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    setUp(lived)
    lived.use(to: try lived.date(8, 1))
    #expect(lived.isShut)
    return (lived, try #require(lived.phone as? MadeUpIPhone))
  }

  private func setUp(_ lived: Lived) {
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
  }

  @discardableResult
  private func open(_ lived: Lived, _ phone: MadeUpIPhone) -> Date? {
    BareWayOut(phone).open(at: lived.now, in: lived.calendar).locksAgain
  }

  /// The look that the app was stuck in goes on after the tap.
  @Test func aLookThatWasUnderWay() throws {
    let (lived, phone) = try locked()
    phone.timers[LockBook.middayName] = nil
    let (now, calendar) = (lived.now, lived.calendar)
    var isTapped = false
    phone.refuses = { [unowned phone] _ in
      if !isTapped {
        isTapped = true
        _ = BareWayOut(phone).open(at: now, in: calendar)
      }
      return false
    }
    lived.ask(nil)
    #expect(isTapped && !lived.isShut)
  }

  /// Another of the lock's timers calls during the 5 minutes, and iPhone gives it an empty list.
  @Test func anEmptyListOfTimers() throws {
    let (lived, phone) = try locked()
    open(lived, phone)
    lived.now += 60
    phone.hidesTimers = true
    lived.ask(nil, .timer("midday", isStart: true))
    #expect(!lived.isShut)
  }

  /// The clock was ahead at the tap, and is put right before the lock looks.
  @Test(arguments: [1.0, 24, 240]) func theClockWasAhead(hours: Double) throws {
    let (lived, phone) = try locked()
    lived.now += hours * 3600
    open(lived, phone)
    lived.now -= hours * 3600 - 10
    lived.ask(nil)
    #expect(!lived.isShut)
    lived.use(to: lived.now + 600)
    #expect(lived.isShut)
  }

  /// The clock goes on an hour in the 5 minutes, and iPhone's own seconds say so.
  @Test(arguments: [false, true]) func theClockGoesOnAnHour(bare: Bool) throws {
    let (lived, phone) = try locked()
    phone.ticks = Ticks(boot: "1", seconds: 0)
    lived.ask(nil)
    if bare { open(lived, phone) } else { lived.send(.unlock(.urgent)) }
    phone.ticks?.seconds += 60
    lived.now += 3660
    lived.ask(nil)
    #expect(!lived.isShut)
  }

  /// "Lock again" is cut off at some step of it.
  @Test(arguments: 0..<40) func lockAgainCutOff(steps: Int) throws {
    let (lived, phone) = try locked()
    open(lived, phone)
    lived.now += 60
    phone.steps = steps
    lived.send(.lockAgain, .tap)
    phone.steps = nil
    let wasShut = lived.isShut
    lived.now += 60
    lived.ask(nil)
    #expect(!wasShut || lived.isShut)
  }

  /// Nobody opened them at 7, and the app can't open. That's no unlock of the night's.
  @Test(arguments: [false, true]) func openedAfterTheNight(bare: Bool) throws {
    let (lived, phone) = try locked()
    lived.now = try lived.date(8, 7, 2)
    #expect(lived.isShut)
    if bare { open(lived, phone) } else { lived.send(.unlock(.urgent)) }
    lived.ask(nil)
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 13))
    #expect(lived.book.nights.last?.urgent == 0)
  }

  /// Everything is deleted before or after the tap, and set up again.
  @Test(arguments: [true, false]) func aroundADeletion(tapFirst: Bool) throws {
    let (lived, phone) = try locked()
    if tapFirst { open(lived, phone) }
    phone.hidesTimers = tapFirst
    lived.send(.deleteEverything)
    phone.hidesTimers = false
    if !tapFirst { open(lived, phone) }
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 12))
    #expect(!lived.isShut)
    setUp(lived)
    lived.use(to: try lived.date(9, 1))
    #expect(lived.isShut && lived.book.note?.urgent == 0 && lived.broken() == nil)
  }

  enum Bad: CaseIterable { case half, noise, empty, newer, gone, nowhere, shut }

  /// Any kind of file. It opens, stays open 5 minutes whatever looks, and is open in the morning.
  @Test(arguments: Bad.allCases, [false, true]) func anyFile(bad: Bad, isFull: Bool) throws {
    let (lived, phone) = try locked()
    let whole = try #require(phone.files[LockFiles.book])
    switch bad {
    case .half: phone.files[LockFiles.book] = whole.prefix(whole.count / 2)
    case .noise: phone.files[LockFiles.book] = Data([0, 255, 3])
    case .empty: phone.files[LockFiles.book] = Data()
    case .newer: phone.saved = .newer
    case .gone: phone.saved = .nothing
    case .nowhere: phone.saved = .nowhere
    case .shut: phone.saved = .unreadable
    }
    phone.canWrite = !isFull
    let end = try #require(open(lived, phone))
    #expect(!lived.isShut)
    while lived.now < end - 3 {
      lived.use(to: min(lived.now + 60, end - 3))
      for wake in [LockWake.app, .tap, .place] { lived.ask(nil, wake) }
      #expect(!lived.isShut, "\(lived.now)")
    }
    lived.use(to: try lived.date(8, 7, 5))
    lived.ask(nil)
    #expect(!lived.isShut)
    phone.canWrite = true
    lived.use(to: try lived.date(8, 13))
    #expect(!lived.isShut)
  }

  /// Around the hour the clock says twice, and the one it skips, against the lock's own.
  @Test(arguments: [3, 11], 0..<12) func theClocksChange(month: Int, step: Int) throws {
    let lived = Lived(onIPhone: true)
    let day = month == 3 ? 14 : 7
    lived.now = try lived.date(day - 1, 14, month: month, year: 2027)
    setUp(lived)
    let at = try lived.date(day, 0, 40, month: month, year: 2027)
    lived.use(to: at + Double(step) * 900)
    let own = Lived(copying: lived)
    open(lived, try #require(lived.phone as? MadeUpIPhone))
    own.send(.unlock(.urgent))
    var (bare, theirs) = (0, 0)
    while lived.now < at + 5 * 3600 {
      for one in [lived, own] { one.use(to: one.now + 60) }
      bare += lived.isShut ? 0 : 1
      theirs += own.isShut ? 0 : 1
    }
    #expect(abs(bare - theirs) <= 1, "\(bare) minutes against \(theirs)")
  }
}
