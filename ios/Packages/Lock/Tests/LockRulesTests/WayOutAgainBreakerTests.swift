import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// Hands every call on to the phone, and does something else just before one of them: what another
/// program does between two steps of this one.
private final class Between: ScreenTime, LockDisk {
  let phone: MadeUpIPhone
  var left: Int
  let other: () -> Void

  init(_ phone: MadeUpIPhone, _ step: Int, _ other: @escaping () -> Void) {
    (self.phone, left, self.other) = (phone, step, other)
  }
  private func step() {
    left -= 1
    if left == -1 { other() }
  }
  func timers() -> [String] {
    step()
    return phone.timers()
  }
  func start(_ name: String, _ hours: TimerHours) -> Bool {
    step()
    return phone.start(name, hours)
  }
  func stop(_ names: [String]) {
    step()
    phone.stop(names)
  }
  func shut(_ shield: String, _ apps: AppChoice) {
    step()
    phone.shut(shield, apps)
  }
  func open(_ shield: String) {
    step()
    phone.open(shield)
  }
  func isShut(_ shield: String) -> Bool {
    step()
    return phone.isShut(shield)
  }
  func canRead(_ apps: AppChoice) -> Bool { phone.canRead(apps) }
  func look(at name: String) -> OnDisk {
    step()
    return phone.look(at: name)
  }
  func put(_ data: Data, at name: String) -> Bool {
    step()
    return phone.put(data, at: name)
  }
  func remove(_ name: String) {
    step()
    phone.remove(name)
  }
  func move(_ name: String, to other: String) -> Bool {
    step()
    return phone.move(name, to: other)
  }
  func stamp(of name: String) -> Stamp { phone.stamp(of: name) }
  func hasEarlierLock() -> Bool { phone.hasEarlierLock() }
}

/// The last way out and a look at the lock at the same time, at every step of either.
struct WayOutAgainBreakerTests {
  private func at(_ hour: Int, _ minute: Int = 0) throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(hour < 12 ? 8 : 7, hour, minute))
    return (lived, try #require(lived.phone as? MadeUpIPhone))
  }

  @discardableResult
  private func open(_ lived: Lived, _ phone: MadeUpIPhone) -> Date? {
    BareWayOut(phone).open(at: lived.now, in: lived.calendar).locksAgain
  }

  /// `clock` is what the phone's clock says while the look goes on.
  private func look(
    _ lived: Lived, _ between: Between, _ wake: LockWake = .app, clock: (() -> Date)? = nil
  ) {
    var known = PhoneLock.Known()
    (known.phone, known.access) = (lived.phone.id, .allowed)
    LockRun(
      PhoneLock(between, between, in: lived.calendar, known, clock: clock), in: lived.calendar
    )
    .wake(wake, id: UUID(), at: lived.now)
  }

  /// `late` is how long the look had been stuck by the tap.
  @Test(arguments: [0.0, 20, 120, 400], [false, true])
  func tappedInsideALook(late: Double, startsALock: Bool) throws {
    for step in 0..<60 {
      let (lived, phone) = try startsALock ? at(23, 9) : at(1)
      if startsALock { lived.now += 60 }
      let tap = lived.now + late
      var end: Date?
      let began = lived.now
      look(
        lived,
        Between(phone, step) {
          end = BareWayOut(phone).open(at: tap, in: lived.calendar).locksAgain
        }, clock: { end == nil ? began : tap })
      guard let end else { return }
      #expect(!lived.isShut, "step \(step): shut right after")
      for by in [1.0, 60, 200, 295] {
        lived.now = tap + by
        lived.ask(nil)
        #expect(!lived.isShut, "step \(step): shut \(by) seconds after")
        if lived.isShut { return }
      }
      lived.use(to: end + 60)
      #expect(lived.isShut && lived.broken() == nil)
      #expect(startsALock || lived.book.note?.urgent == 1, "step \(step)")
    }
  }

  @Test func aLookInsideTheTap() throws {
    for step in 0..<20 {
      let (lived, phone) = try at(1)
      let between = Between(phone, step) { lived.ask(nil) }
      let end = BareWayOut(phone, through: between).open(at: lived.now, in: lived.calendar)
        .locksAgain
      lived.now += 60
      lived.ask(nil)
      #expect(!lived.isShut, "step \(step)")
      lived.use(to: try #require(end) + 60)
      #expect(lived.isShut && lived.book.note?.urgent == 1, "step \(step)")
    }
  }

  /// iPhone gives an empty list to every timer that calls, for 3 nights.
  @Test(arguments: [false, true]) func neverAnyTimers(tapped: Bool) throws {
    let (lived, phone) = try at(20)
    phone.hidesTimers = true
    for day in 8...10 {
      lived.use(to: try lived.date(day, 1))
      #expect(lived.isShut, "\(day)")
      if tapped {
        let end = try #require(open(lived, phone))
        lived.use(to: end - 5)
        #expect(!lived.isShut, "\(day)")
        lived.use(to: end + 60)
        #expect(lived.isShut, "\(day)")
      }
      lived.use(to: try lived.date(day, 7, 3))
      #expect(!lived.isShut, "\(day)")
    }
  }

  /// A daytime lock starts in the 5 minutes, and iPhone gives its timer an empty list.
  @Test func anEmptyListAsAnotherLockStarts() throws {
    let (lived, phone) = try at(1)
    lived.send(
      .saveDaytime(
        DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: .init(6), to: .init(8))))
    lived.use(to: try lived.date(8, 5, 58))
    let end = try #require(open(lived, phone))
    phone.hidesTimers = true
    lived.use(to: end - 5)
    #expect(!lived.isShut)
  }

  /// Another tap after "Lock again".
  @Test(arguments: [20.0, 40, 90, 200], [0.0, 3600]) func lockAgainBetween(
    apart: Double, ahead: Double
  ) throws {
    let (lived, phone) = try at(1)
    lived.now += ahead
    open(lived, phone)
    lived.now += 10 - ahead
    lived.ask(nil)
    lived.send(.lockAgain, .tap)
    #expect(lived.isShut)
    lived.now += apart
    let end = try #require(open(lived, phone))
    for wake in [LockWake.app, .tap] { lived.ask(nil, wake) }
    lived.use(to: end - 5)
    #expect(!lived.isShut)
    lived.use(to: end + 60)
    #expect(lived.isShut && lived.broken() == nil)
    lived.use(to: end + 3 * 3600)
    #expect(lived.isShut)
  }

  /// The phone is in another time zone a minute after the tap. The app looks, or nobody does.
  @Test(
    arguments: ["America/Vancouver", "America/Halifax", "Europe/London", "Asia/Tokyo"],
    [false, true])
  func anotherTimeZone(zone: String, isLooked: Bool) throws {
    let (lived, phone) = try at(1)
    let own = Lived(copying: lived)
    let end = try #require(open(lived, phone))
    own.send(.unlock(.urgent))
    for one in [lived, own] {
      one.now += 60
      one.calendar.timeZone = try #require(TimeZone(identifier: zone))
      if isLooked { one.ask(nil) }
      #expect(!one.isShut)
    }
    var (bare, theirs) = (0, 0)
    for _ in 0..<(9 * 60) {
      for one in [lived, own] { one.use(to: one.now + 60) }
      bare += lived.isShut ? 0 : 1
      theirs += own.isShut ? 0 : 1
    }
    #expect(abs(bare - theirs) <= 1, "\(bare) minutes against \(theirs), end \(end)")
  }
}
