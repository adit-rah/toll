import Foundation
import Promises
import Synchronization

@testable import LockDevice
@testable import LockRules

/// One program's calls to iPhone and to the lock's files. None is made before it's told to.
final class Lane: Sendable {
  private let arrived = DispatchSemaphore(value: 0)
  private let go = DispatchSemaphore(value: 0)
  private let over = Flag()

  final class Flag: @unchecked Sendable {  // Only touched by whoever's turn it is.
    var isUp = false
  }
  var isOver: Bool { over.isUp }

  /// Before each call.
  func step() {
    arrived.signal()
    go.wait()
  }
  /// On a thread of its own, up to its first call.
  func run(_ work: @escaping @Sendable () -> Void) {
    Thread.detachNewThread { [self] in
      work()
      over.isUp = true
      arrived.signal()
    }
    arrived.wait()
  }
  /// Makes this many calls, or all that are left.
  func goOn(_ count: Int = .max) {
    var left = count
    while !isOver, left > 0 {
      go.signal()
      arrived.wait()
      left -= 1
    }
  }
}

/// `@unchecked`: only one lane moves at a time.
final class Via: ScreenTime, LockDisk, @unchecked Sendable {
  let phone: MadeUpIPhone
  let lane: Lane
  init(_ phone: MadeUpIPhone, _ lane: Lane) { (self.phone, self.lane) = (phone, lane) }
  private var hasFiles = false
  private func then<T>(_ body: () -> T) -> T {
    if !hasFiles { lane.step() }
    return body()
  }
  /// Nobody else reads or writes the files meanwhile, so it's one step.
  func alone(_ body: () -> Void) {
    lane.step()
    hasFiles = true
    body()
    hasFiles = false
  }
  func timers() -> [String] { then { phone.timers() } }
  func start(_ name: String, _ hours: TimerHours) -> Bool { then { phone.start(name, hours) } }
  func stop(_ names: [String]) { then { phone.stop(names) } }
  func shut(_ shield: String, _ apps: AppChoice) { then { phone.shut(shield, apps) } }
  func open(_ shield: String) { then { phone.open(shield) } }
  func isShut(_ shield: String) -> Bool { then { phone.isShut(shield) } }
  func canRead(_ apps: AppChoice) -> Bool { phone.canRead(apps) }
  func look(at name: String) -> OnDisk { then { phone.look(at: name) } }
  func put(_ data: Data, at name: String) -> Bool { then { phone.put(data, at: name) } }
  func remove(_ name: String) { then { phone.remove(name) } }
  func move(_ name: String, to other: String) -> Bool { then { phone.move(name, to: other) } }
  func hasEarlierLock() -> Bool { phone.hasEarlierLock() }
  func stamp(of name: String) -> Stamp { then { phone.stamp(of: name) } }
}

/// What one program does at the lock.
struct AtTheLock: Sendable, CustomStringConvertible {
  var wake: LockWake
  var command: LockCommand?
  init(_ wake: LockWake, _ command: LockCommand? = nil) {
    (self.wake, self.command) = (wake, command)
  }
  var description: String { "\(wake) \(command.map { "\($0)" } ?? "")" }
}

/// One program's calls, on a phone it shares with others. `before` is told of each, and the program waits
/// for as long as that takes.
final class SlowProgram: ScreenTime, LockDisk, Sendable {
  enum Call: Equatable {
    case list, start, stop, shut, open, ask
    case look(String)
    case put(String)
  }
  let phone: CountedPhone
  let before = Hook<Call>()
  init(_ phone: CountedPhone) { self.phone = phone }

  /// The next one of this kind isn't answered until the gate opens. `skips` go through before it.
  func holds(_ call: Call, skips: Int = 0, _ gate: Gate) {
    let left = Mutex(skips)
    before.now = { made in
      guard made == call else { return }
      let isIt = left.withLock { left in
        defer { left -= 1 }
        return left == 0
      }
      if isIt { gate.pass() }
    }
  }
  private func reach(_ call: Call) { before.now?(call) }

  func timers() -> [String] {
    reach(.list)
    return phone.timers()
  }
  func start(_ name: String, _ hours: TimerHours) -> Bool {
    reach(.start)
    return phone.start(name, hours)
  }
  func stop(_ names: [String]) {
    reach(.stop)
    phone.stop(names)
  }
  func shut(_ shield: String, _ apps: AppChoice) {
    reach(.shut)
    phone.shut(shield, apps)
  }
  func open(_ shield: String) {
    reach(.open)
    phone.open(shield)
  }
  func isShut(_ shield: String) -> Bool {
    reach(.ask)
    return phone.isShut(shield)
  }
  func canRead(_ apps: AppChoice) -> Bool { phone.canRead(apps) }
  func look(at name: String) -> OnDisk {
    reach(.look(name))
    return phone.look(at: name)
  }
  func put(_ data: Data, at name: String) -> Bool {
    reach(.put(name))
    return phone.put(data, at: name)
  }
  func remove(_ name: String) { phone.remove(name) }
  func move(_ name: String, to other: String) -> Bool { phone.move(name, to: other) }
  func stamp(of name: String) -> Stamp {
    reach(.look(name))
    return phone.stamp(of: name)
  }
  func hasEarlierLock() -> Bool { phone.hasEarlierLock() }

  func here(
    isApp: Bool, _ alone: @escaping @Sendable (() -> Void) -> Void
  ) -> LockHere {
    let access: @Sendable () -> Access = { [phone] in phone.within { $0.access } }
    return LockHere.madeUp(
      phone: nil, access: isApp ? access : nil, lastBook: isApp ? LastBook(phone.used) : nil,
      alone: alone,
      make: { [self] (known: PhoneLock.Known, last: LastBook?) -> PhoneLock? in
        var known = known
        // The made-up phone's own seconds, taken as iPhone's are: before anyone waits.
        known.ticks = Ticks(
          boot: "0", seconds: phone.within { $0.now.timeIntervalSinceReferenceDate })
        return PhoneLock(
          self, self, in: .current, known, lastBook: last,
          clock: { [phone] in phone.within { $0.now } })
      })
  }
}
