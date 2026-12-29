import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

/// "It's urgent" for an app that can't open: with the lock's files out of reach, and with the lock's own
/// "It's urgent" perhaps still on its way.
struct BareWayOutTests {
  private func locked() throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(8, 1))
    #expect(lived.isShut)
    return (lived, try #require(lived.phone as? MadeUpIPhone))
  }

  @discardableResult
  private func open(_ lived: Lived, _ phone: MadeUpIPhone) -> Date? {
    BareWayOut(phone, wait: { _ in }).open(at: lived.now, in: lived.calendar).locksAgain
  }

  /// Whatever wakes the lock meanwhile, they're open for 5 minutes and shut after, and it's one of the
  /// night's unlocks.
  @Test(arguments: [LockWake.app, .tap, .place, .timer("midday", isStart: true)])
  func openForFiveMinutesAndCountedOnce(wake: LockWake) throws {
    let (lived, phone) = try locked()
    let end = try #require(open(lived, phone))
    #expect(end == lived.now + 300 && !BareWayOut(phone).areAppsLocked())
    lived.now += 60
    for _ in 0..<3 { lived.ask(nil, wake) }
    #expect(!lived.isShut && lived.broken() == nil)
    #expect(lived.status.state == .unlocked(.urgent, locksAgain: end))
    lived.use(to: end - 1)
    #expect(!lived.isShut)
    lived.use(to: end + 60)
    #expect(lived.isShut && lived.broken() == nil)
    lived.use(to: try lived.date(8, 8))
    let night = try #require(lived.book.nights.last)
    #expect(night.urgent == 1 && night.unlocks == 0 && night.unlockedAt == [end - 300])
    #expect(!phone.timers.keys.contains { $0.hasPrefix(LockBook.wayOutName) })
  }

  /// Nobody wakes the lock before the timer does, a moment early.
  @Test(arguments: [0.0, 1]) func onlyItsOwnTimerCalls(early: Double) throws {
    let (lived, phone) = try locked()
    let end = try #require(open(lived, phone))
    let name = try #require(phone.timers.keys.first { $0.hasPrefix(LockBook.wayOutName) })
    lived.now = end - early
    phone.hidesTimers = true
    lived.ask(nil, .timer(name, isStart: true))
    #expect(lived.isShut && lived.book.note?.urgent == 1)
    phone.hidesTimers = false
    lived.ask(nil)
    #expect(lived.isShut && lived.book.note?.urgent == 1 && lived.broken() == nil)
  }

  /// Used twice before any look, and iPhone's list is hidden when the second one's timer calls. The look
  /// after it finds the first, and the night has both.
  @Test func usedTwiceBothAreCounted() throws {
    let (lived, phone) = try locked()
    let first = try #require(open(lived, phone))
    let had = Set(phone.timers.keys)
    lived.now += 1500
    let end = try #require(open(lived, phone))
    let name = try #require(
      phone.timers.keys.first { $0.hasPrefix(LockBook.wayOutName) && !had.contains($0) })
    lived.now = end - 1
    phone.hidesTimers = true
    lived.ask(nil, .timer(name, isStart: true))
    #expect(lived.isShut && lived.book.note?.urgent == 1)
    phone.hidesTimers = false
    lived.ask(nil)
    #expect(lived.isShut && lived.book.note?.urgent == 2 && lived.broken() == nil)
    #expect(lived.book.note.map { Set($0.unlockedAt) } == [first - 300, end - 300])
  }

  /// It touches no file, whatever state they're in, and nothing it leaves shuts anything by surprise.
  @Test(arguments: [FakePhone.Saved.book, .newer, .unreadable, .nothing, .nowhere])
  func noFileIsTouched(saved: FakePhone.Saved) throws {
    let (lived, phone) = try locked()
    phone.saved = saved
    phone.canWrite = false
    let files = phone.files
    #expect(BareWayOut(phone).areAppsLocked())
    let end = try #require(open(lived, phone))
    #expect(!lived.isShut && phone.files == files)
    phone.canWrite = true
    for wake in [LockWake.app, .tap, .timer("midday", isStart: true)] { lived.ask(nil, wake) }
    #expect(!lived.isShut)
    // The file can be read again.
    if saved == .unreadable { phone.saved = .book }
    lived.use(to: end + 60)
    #expect(lived.isShut == [.book, .newer, .unreadable].contains(saved))
    lived.use(to: try lived.date(8, 8))
    #expect(!lived.isShut)
  }

  @Test func refusedItOpensAllTheSame() throws {
    let (lived, phone) = try locked()
    phone.refuses = { _ in true }
    #expect(open(lived, phone) == nil && !lived.isShut)
    phone.refuses = { _ in false }
    lived.now += 60
    lived.ask(nil)
    // Nothing says they were opened, so the night goes on.
    #expect(lived.isShut && lived.broken() == nil && lived.book.note?.urgent == 0)
    // The locked app still has its own way out, with a timer or without.
    for refuses in [false, true] {
      phone.refuses = { _ in refuses }
      #expect(lived.send(.unlock(.urgent), .tap)?.refusal == nil && !lived.isShut)
      phone.refuses = { _ in false }
      lived.use(to: lived.now + 360)
      // Without one, the next look locks them again.
      if refuses { lived.ask(nil) }
      #expect(lived.isShut && lived.broken() == nil)
    }
    #expect(lived.book.note?.urgent == 2)
  }

  /// iPhone refuses the timer, and a look that was going on shuts them at any moment of the tap.
  @Test(arguments: 1...LockNumbers.looksAfterRefusal)
  func refusedWhileALookGoesOn(shutsAfter: Int) throws {
    let (lived, phone) = try locked()
    phone.refuses = { _ in true }
    var waited: [TimeInterval] = []
    let opened = BareWayOut(
      phone,
      wait: { seconds in
        waited.append(seconds)
        #expect(waited.count == 1 || !lived.isShut)
        if waited.count == shutsAfter {
          lived.ask(nil)
          #expect(lived.isShut)
        }
      }
    ).open(at: lived.now, in: lived.calendar)
    #expect(opened.locksAgain == nil && !lived.isShut)
    #expect(waited.reduce(0, +) == 3)
  }

  /// With its timer it answers at once.
  @Test func itWaitsForNothingWhenAllIsWell() throws {
    let (lived, phone) = try locked()
    let opened = BareWayOut(phone, wait: { _ in Issue.record("it waited") })
      .open(at: lived.now, in: lived.calendar)
    #expect(opened.locksAgain != nil)
  }

  /// iPhone takes 20 timers, and has them all.
  @Test func withNoRoomItMakesSome() throws {
    let (lived, phone) = try locked()
    for index in phone.timers.count..<LockNumbers.timers {
      let timer = LockTimer(
        name: "phonetest.\(index)", hours: .daily(from: .init(1), to: .init(2)))
      #expect(phone.start(timer.name, TimerHours(timer, in: lived.calendar)))
    }
    phone.refuses = { [unowned phone] _ in phone.timers.count >= LockNumbers.timers }
    let end = try #require(open(lived, phone))
    lived.now += 60
    lived.ask(nil)
    #expect(!lived.isShut)
    // There's room again.
    for name in phone.timers.keys where name.hasPrefix("phonetest") { phone.timers[name] = nil }
    phone.refuses = { _ in false }
    lived.now += 60
    lived.ask(nil)
    #expect(!lived.isShut && lived.broken() == nil)
    #expect(phone.timers.keys.contains(LockBook.middayName))
    lived.use(to: end + 60)
    #expect(lived.isShut)
  }

  /// This unlock's own timer is refused. The one that's there stays, and locks them again.
  @Test func theMarkStaysWhenTheLocksOwnTimerIsRefused() throws {
    let (lived, phone) = try locked()
    let end = try #require(open(lived, phone))
    phone.refuses = { $0.name.hasPrefix("relock.") }
    lived.now += 60
    lived.ask(nil)
    #expect(!lived.isShut)
    lived.use(to: end + 60)
    #expect(lived.isShut && lived.book.note?.urgent == 1)
  }

  /// The lock's own "It's urgent" answers late, before or after, or stops at any step of it.
  @Test(arguments: [true, false], 0..<40)
  func bothAreOne(ownFirst: Bool, steps: Int) throws {
    let (lived, phone) = try locked()
    let tapped = lived.now
    func own() {
      phone.steps = steps
      lived.run.wake(.app, .unlock(.urgent), id: UUID(), at: tapped)
      phone.steps = nil
    }
    if ownFirst { own() }
    lived.now += 3
    let end = try #require(open(lived, phone))
    if !ownFirst { own() }
    #expect(!lived.isShut)
    lived.now += 30
    lived.ask(nil)
    #expect(!lived.isShut && lived.broken() == nil)
    lived.use(to: end + 60)
    #expect(lived.isShut && lived.book.note?.urgent == 1, "\(lived.book.note?.urgent ?? -1)")
  }

  /// The clock is set back before anything looked. It's 5 minutes from that look then, not half an hour.
  @Test(arguments: [-1800.0, -90, 120], [false, true])
  func theClockMovesMeanwhile(step: Double, refused: Bool) throws {
    let (lived, phone) = try locked()
    let end = try #require(open(lived, phone))
    if refused { phone.refuses = { $0.name.hasPrefix("relock.") } }
    lived.now += 60 + step
    lived.ask(nil)
    #expect(!lived.isShut && (refused || lived.broken() == nil))
    let left = min(end, lived.now + 300)
    #expect(lived.status.state == .unlocked(.urgent, locksAgain: left))
    lived.use(to: left - 30)
    lived.ask(nil)
    #expect(lived.status.state == .unlocked(.urgent, locksAgain: left))
    lived.use(to: left + 60)
    // With no timer of its own, it's the next look that locks them.
    if refused { lived.ask(nil) }
    #expect(lived.isShut && lived.book.note?.urgent == 1)
  }

  /// Two taps a moment apart are one, and later ones start the 5 minutes again.
  @Test(arguments: [(5.0, 1), (200, 2)]) func tappedTwice(apart: Double, times: Int) throws {
    let (lived, phone) = try locked()
    open(lived, phone)
    lived.now += apart
    let end = try #require(open(lived, phone))
    lived.now += 5
    lived.ask(nil)
    #expect(lived.status.state == .unlocked(.urgent, locksAgain: end))
    #expect(lived.book.note?.urgent == times)
    lived.use(to: end + 60)
    #expect(lived.isShut && lived.book.note?.urgent == times)
  }

  /// Nobody looks until the morning, and the night's record is true all the same.
  @Test func thePhoneLiesUnusedAfter() throws {
    let (lived, phone) = try locked()
    let end = try #require(open(lived, phone))
    lived.skip(to: try lived.date(8, 9))
    lived.hear()
    lived.ask(nil)
    #expect(!lived.isShut && lived.broken() == nil)
    #expect(lived.book.nights.last?.urgent == 1)
    #expect(lived.book.nights.last?.unlockedAt == [end - 300])
  }

  /// Against the same nights with the lock's own "It's urgent", at any moment of three days.
  @Test(arguments: 0..<40) func itsAsGoodAsTheLocksOwn(seed: Int) throws {
    var dice = Dice(seed: UInt64(seed) &+ 900)
    let (first, _) = try locked()
    first.send(
      .saveDaytime(
        DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: .init(7, 1), to: .init(8))))
    first.use(to: first.now + Double(Int.random(in: 0..<3 * 86_400, using: &dice)))
    // Half of them around the time one lock ends and the next begins.
    if seed % 2 == 0 {
      first.use(to: try first.date(12, 6, 54))
      first.use(to: first.now + Double(Int.random(in: 0..<600, using: &dice)))
    }
    let (own, bare) = (Lived(copying: first), Lived(copying: first))
    let phone = try #require(bare.phone as? MadeUpIPhone)
    let wasShut = own.isShut
    own.send(.unlock(.urgent))
    open(bare, phone)
    bare.ask(nil)
    let end = own.now + 86_400
    while own.now < end {
      #expect(bare.broken() == nil)
      if wasShut {
        #expect(own.isShut == bare.isShut, "at \(own.now)")
        #expect(own.status.state == bare.status.state)
      }
      for one in [own, bare] { one.use(to: one.now + 60) }
    }
    if wasShut { #expect(own.book.nights == bare.book.nights) }
  }
}
