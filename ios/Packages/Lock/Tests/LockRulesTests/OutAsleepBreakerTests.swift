import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// iPhone puts the app to sleep right before any one of the calls of its own way out: all of its threads stop
/// there. It wakes 10 minutes, an hour or 8 hours later and goes on, or is ended a few calls after that. Until then only
/// iPhone's timers wake the lock.
@Suite(.serialized) struct OutAsleepBreakerTests {
  /// The app's calls to iPhone, to the disk and to the clock.
  private final class Sleepy: ScreenTime, LockDisk, Sendable {
    private struct State {
      var made = 0
      var sleepsAt: Int
      var isAwake = false
      /// How many more it makes after waking. Nil is all of them.
      var left: Int?
      var isLetGo = false
      var isStopped = false
      var isAsleep = false
    }
    private let phone: CountedPhone
    private let state: Mutex<State>
    private let refuses: Bool
    init(_ phone: CountedPhone, sleepsAt: Int, refuses: Bool) {
      self.phone = phone
      self.refuses = refuses
      state = Mutex(State(sleepsAt: sleepsAt))
    }
    var isAsleep: Bool { state.withLock { $0.isAsleep } }
    var isStopped: Bool { state.withLock { $0.isStopped } }
    func wake(for calls: Int?) {
      state.withLock {
        $0.isAwake = true
        $0.left = calls
      }
    }
    /// So that no thread is left. Nothing it does counts by then.
    func letGo() { state.withLock { $0.isLetGo = true } }
    /// Whether the call is still made.
    private func reach() -> Bool {
      let sleeps = state.withLock { state in
        if !state.isAwake, state.made >= state.sleepsAt { state.isAsleep = true }
        state.made += 1
        return state.isAsleep
      }
      while sleeps, !state.withLock({ $0.isAwake || $0.isLetGo }) {
        Thread.sleep(forTimeInterval: 0.002)
      }
      return state.withLock { state in
        if state.isLetGo { return false }
        guard state.isAwake, let left = state.left else { return true }
        state.left = left - 1
        if left <= 0 { state.isStopped = true }
        return left > 0
      }
    }
    func timers() -> [String] { reach() ? phone.timers() : [] }
    func start(_ name: String, _ hours: TimerHours) -> Bool {
      reach() && !(refuses && name.hasPrefix("wayout.")) && phone.start(name, hours)
    }
    func stop(_ names: [String]) { if reach() { phone.stop(names) } }
    func shut(_ shield: String, _ apps: AppChoice) { if reach() { phone.shut(shield, apps) } }
    func open(_ shield: String) { if reach() { phone.open(shield) } }
    func isShut(_ shield: String) -> Bool { reach() && phone.isShut(shield) }
    func canRead(_ apps: AppChoice) -> Bool { phone.canRead(apps) }
    func look(at name: String) -> OnDisk { reach() ? phone.look(at: name) : .nothing }
    func put(_ data: Data, at name: String) -> Bool { reach() && phone.put(data, at: name) }
    func remove(_ name: String) { if reach() { phone.remove(name) } }
    func move(_ name: String, to other: String) -> Bool { reach() && phone.move(name, to: other) }
    func stamp(of name: String) -> Stamp { reach() ? phone.stamp(of: name) : .none }
    func hasEarlierLock() -> Bool { false }
    func now() -> Date {
      _ = reach()
      return phone.within { $0.now }
    }
  }

  private static func number(_ name: String) -> Int? {
    ProcessInfo.processInfo.environment[name].flatMap { Int($0) }
  }
  #if canImport(Darwin)
    private static let every = number("EVERY") ?? 1
  #else
    private static let every = number("EVERY") ?? 7
  #endif

  private struct Case: CustomStringConvertible {
    var way: LockCommand
    var refuses: Bool
    var sleeps: TimeInterval
    var ends: Int?
    var description: String {
      "\(way)\(refuses ? " refused" : ""), \(Int(sleeps / 60)) min, \(ends.map { "ended after \($0)" } ?? "goes on")"
    }
  }

  /// What's wrong, or nil when it was over before that call.
  private func life(_ one: Case, sleepsAt: Int) async throws -> [String]? {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let turn = OneAtATime()
    let start = phone.goes(to: day + 9 * 3600 + 2400)
    await phone.program(turn, isApp: true).ask(nil, at: start)
    for _ in 0..<3 { _ = phone.within { $0.calls(at: $0.now) } }
    let monitor = phone.program(turn, isApp: false)
    let sleepy = Sleepy(phone, sleepsAt: sleepsAt, refuses: one.refuses)
    let looks = Mutex(0)
    let isOver = Mutex(false)
    let calendar = Calendar.current
    Thread.detachNewThread {
      _ = BareWayOut(
        sleepy, clock: { sleepy.now() }, disk: { sleepy },
        look: { if !sleepy.isStopped { looks.withLock { $0 += 1 } } }, wait: { _ in }
      ).open(at: start, in: calendar, one.way)
      isOver.withLock { $0 = true }
    }
    while !sleepy.isAsleep, !isOver.withLock({ $0 }) { try await Task.sleep(for: .milliseconds(1)) }
    guard sleepy.isAsleep else { return nil }
    // Its other thread comes to rest as well.
    try await Task.sleep(for: .milliseconds(3))
    var wrong: [String] = []
    let lasts: TimeInterval = one.way == .unlockForHelp ? 3600 : 300
    let morning = day + 17 * 3600
    func isShut() -> Bool { phone.within { !$0.shields.isEmpty } }
    let wasOpen = !isShut()
    func use(to end: Date, _ check: (Date) -> Void) async {
      var now = phone.within { $0.now }
      while now < end {
        let isNear =
          now < start + lasts + 600 || now > end - 600 || abs(now.timeIntervalSince(morning)) < 900
        now = phone.goes(to: min(end, now + (isNear ? 60 : 600)))
        for call in phone.within({ $0.calls(at: now) }) { await monitor.ask(nil, call, at: now) }
        check(now)
      }
    }
    // Nobody can take back a single call that goes through as the app wakes, right before it's ended. The other
    // programs know that a way out wasn't finished, and look every 20 minutes at the least.
    let untilALook = one.ends == nil ? 0 : LockNumbers.mindedOften
    func check(_ now: Date, after: Date) {
      if now >= morning {
        if now > morning + 120, now > after + 120, isShut() {
          wrong.append("locked past the unlock time")
        }
      } else if now >= after + 120 + (after > start ? untilALook : 0), now > start + lasts + 120,
        !isShut()
      {
        wrong.append("open")
      } else if now > start, now < start + lasts, wasOpen, isShut() {
        wrong.append("shut in their time")
      }
    }
    let wakes = start + one.sleeps
    await use(to: wakes) { check($0, after: start) }
    wrong = wrong.map { "\($0) while it sleeps" }
    sleepy.wake(for: one.ends)
    while !isOver.withLock({ $0 }), !sleepy.isStopped {
      try await Task.sleep(for: .milliseconds(1))
    }
    if looks.withLock({ $0 }) > 0 { await monitor.ask(nil, .place, at: wakes) }
    let before = wrong.count
    await use(to: max(wakes + 1800, morning + 1200)) { check($0, after: wakes) }
    if wrong.count > before { wrong.append("\(looks.withLock { $0 }) looks") }
    sleepy.letGo()
    while !isOver.withLock({ $0 }) { try await Task.sleep(for: .milliseconds(1)) }
    var seen: Set<String> = []
    return wrong.filter { seen.insert($0).inserted }
  }

  @Test(arguments: [600.0, 3600, 28_800], [false, true])
  func asleepAtEachCall(_ sleeps: TimeInterval, refuses: Bool) async throws {
    var wrong: [String: [Int]] = [:]
    for way in [LockCommand.unlock(.urgent), .unlockForHelp] {
      for ends in [nil, 0, 1, 3] as [Int?] {
        let one = Case(way: way, refuses: refuses, sleeps: sleeps, ends: ends)
        for step in stride(from: (ends ?? 5) % Self.every, to: 400, by: Self.every) {
          guard let what = try await life(one, sleepsAt: step) else { break }
          if !what.isEmpty {
            wrong["\(one): \(what.joined(separator: ", "))", default: []].append(step)
          }
        }
      }
    }
    let all = wrong.sorted { $0.key < $1.key }.map { "\($0.key) at \($0.value)" }
    #expect(all.isEmpty, "\(all.count): \(all.joined(separator: "\n"))")
  }
}
