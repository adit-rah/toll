import Foundation
import Promises
import Synchronization

@testable import LockDevice
@testable import LockRules

/// A made-up iPhone that counts what it's asked, with the lock on it as the app has it. Every call but
/// those to files goes to another program on a real one, and takes its time there.
/// `@unchecked`: everything it holds is only touched inside `held`.
final class CountedPhone: ScreenTime, LockDisk, @unchecked Sendable {
  struct Calls: Equatable, CustomStringConvertible {
    var lists = 0
    var starts = 0
    var stops = 0
    var shuts = 0
    var opens = 0
    var asks = 0
    var access = 0
    var reads = 0
    var writes = 0
    var toScreenTime: Int { lists + starts + stops + shuts + opens + asks }
    var description: String {
      "list \(lists), start \(starts), stop \(stops), shut \(shuts), open \(opens), "
        + "isShut \(asks) = \(toScreenTime); access \(access), read \(reads), write \(writes)"
    }
  }

  private let held = NSRecursiveLock()
  let phone: MadeUpIPhone
  let used = WayOutUsed()
  /// Its own shared folder, which one program at a time has.
  let turn = OneAtATime()
  private(set) var calls = Calls()
  /// Counts only what this thread asks, when there is one.
  private var thread: Thread?

  enum Call: Sendable { case list, start, stop, shut, open, ask, access }
  /// Called before Screen Time does what it's asked. Whoever waits in it is not answered.
  let hangs = Hook<Call>()
  private func reach(_ call: Call) { hangs.now?(call) }

  init() { phone = MadeUpIPhone(.current) }

  private func count<T>(_ what: WritableKeyPath<Calls, Int>, _ body: () -> T) -> T {
    held.withLock {
      if thread.map({ $0 == Thread.current }) ?? true { calls[keyPath: what] += 1 }
      return body()
    }
  }
  /// The calls made since it was last asked.
  func since() -> Calls {
    held.withLock {
      defer { calls = Calls() }
      return calls
    }
  }
  /// The calls made by this thread while `body` runs, whatever others ask meanwhile.
  func here(_ body: () -> Void) -> Calls {
    held.withLock { (thread, calls) = (Thread.current, Calls()) }
    body()
    return held.withLock {
      thread = nil
      defer { calls = Calls() }
      return calls
    }
  }
  func within<T>(_ body: (MadeUpIPhone) -> T) -> T { held.withLock { body(phone) } }

  var here: LockHere {
    LockHere.madeUp(
      phone: "this phone",
      access: { [self] in asked() }, lastBook: LastBook(used),
      alone: turn.alone,
      make: { [self] in PhoneLock(self, self, in: .current, $0, lastBook: $1) })
  }

  func asked() -> Access {
    reach(.access)
    return count(\.access) { phone.access }
  }
  func timers() -> [String] {
    reach(.list)
    return count(\.lists) { phone.timers() }
  }
  func start(_ name: String, _ hours: TimerHours) -> Bool {
    reach(.start)
    return count(\.starts) { phone.start(name, hours) }
  }
  func stop(_ names: [String]) {
    reach(.stop)
    count(\.stops) { phone.stop(names) }
  }
  func shut(_ shield: String, _ apps: AppChoice) {
    reach(.shut)
    count(\.shuts) { phone.shut(shield, apps) }
  }
  func open(_ shield: String) {
    reach(.open)
    count(\.opens) { phone.open(shield) }
  }
  func isShut(_ shield: String) -> Bool {
    reach(.ask)
    return count(\.asks) { phone.isShut(shield) }
  }
  func canRead(_ apps: AppChoice) -> Bool { held.withLock { phone.canRead(apps) } }

  func look(at name: String) -> OnDisk { count(\.reads) { phone.look(at: name) } }
  func put(_ data: Data, at name: String) -> Bool { count(\.writes) { phone.put(data, at: name) } }
  func remove(_ name: String) { count(\.writes) { phone.remove(name) } }
  func move(_ name: String, to other: String) -> Bool {
    count(\.writes) { phone.move(name, to: other) }
  }
  func stamp(of name: String) -> Stamp { count(\.reads) { phone.stamp(of: name) } }
  func hasEarlierLock() -> Bool { held.withLock { phone.hasEarlierLock() } }
}
