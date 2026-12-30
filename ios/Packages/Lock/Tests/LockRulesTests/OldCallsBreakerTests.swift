import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// Opening what the earlier lock may have left costs a look 20 calls to iPhone. The monitor has little time, so
/// they come after what it was woken for.
struct OldCallsBreakerTests {
  /// Notes every call by the shield or the timer it's about.
  final class Log: ScreenTime, LockDisk {
    let phone: MadeUpIPhone
    var calls: [String] = []
    init(_ phone: MadeUpIPhone) { self.phone = phone }
    func timers() -> [String] {
      calls.append("list")
      return phone.timers()
    }
    func start(_ name: String, _ hours: TimerHours) -> Bool {
      calls.append("start")
      return phone.start(name, hours)
    }
    func stop(_ names: [String]) {
      calls.append("stop")
      phone.stop(names)
    }
    func shut(_ shield: String, _ apps: AppChoice) {
      calls.append("shut \(shield)")
      phone.shut(shield, apps)
    }
    func open(_ shield: String) {
      calls.append("open \(shield)")
      phone.open(shield)
    }
    func isShut(_ shield: String) -> Bool {
      calls.append("ask \(shield)")
      return phone.isShut(shield)
    }
    func canRead(_ apps: AppChoice) -> Bool { phone.canRead(apps) }
    func look(at name: String) -> OnDisk { phone.look(at: name) }
    func put(_ data: Data, at name: String) -> Bool { phone.put(data, at: name) }
    func remove(_ name: String) { phone.remove(name) }
    func move(_ name: String, to other: String) -> Bool { phone.move(name, to: other) }
    func hasEarlierLock() -> Bool { phone.hasEarlierLock() }
    func stamp(of name: String) -> Stamp { phone.stamp(of: name) }
  }
  static func look(_ lived: Lived, _ phone: MadeUpIPhone, _ wake: LockWake) -> [String] {
    let log = Log(phone)
    let calendar = lived.calendar
    phone.now = lived.now
    _ = LookTurn.take(
      nil, wake, alone: { $0() },
      {
        var known = PhoneLock.Known()
        known.phone = "this phone"
        return PhoneLock(log, log, in: calendar, known, clock: { phone.now })
      }, now: { _ in phone.now },
      { lock, now, wake, _ in LockRun(lock, in: calendar).wake(wake, id: UUID(), at: now) })
    return log.calls
  }

  /// A look that died earlier in the night, or none.
  @Test(arguments: [true, false], [true, false]) func whatItWasWokenForComesFirst(
    isUnlock: Bool, hasDeadLook: Bool
  ) throws {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(8, 1))
    let phone = try #require(lived.phone as? MadeUpIPhone)
    if isUnlock {
      lived.use(to: try lived.date(8, 6, 59))
      lived.now += 60
    } else {
      lived.send(.unlock(.urgent))
      lived.use(to: lived.now + 240)
      lived.now += 60
    }
    if hasDeadLook {
      let mark: [String: Any] = [
        "id": UUID().uuidString, "since": (lived.now - 1800).timeIntervalSinceReferenceDate,
      ]
      phone.files[LockFiles.looking] = try JSONSerialization.data(withJSONObject: [mark])
    }
    phone.now = lived.now
    let due = phone.calls(at: lived.now)
    let wake = try #require(due.first)
    let calls = Self.look(lived, phone, wake)
    let own = isUnlock ? "open lock" : "shut lock"
    let first = try #require(calls.firstIndex(of: own))
    let before = calls[..<first].filter { name in
      OldNames.shields.contains { name.hasSuffix(" \($0)") }
    }
    #expect(lived.isShut != isUnlock)
    #expect(before.isEmpty, "\(before.count) calls for the earlier lock before \(own)")
  }
}
