import Foundation
import Promises
import Synchronization
import Testing

@testable import LockRules
@testable import Start

/// Someone is let out while the lock is looking, in the app or in the monitor's own process. The timer that
/// says so comes after the look has listed iPhone's timers.
@MainActor @Suite(.serialized) struct SlowTimerBreakerTests {
  private func night() async throws -> Someone {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    await someone.front()
    await someone.host.settled()
    try #require(someone.iPhone.isShut)
    return someone
  }

  /// Only iPhone's timers from here, until just before apps lock again. Whether apps are open then.
  private func isOpen(_ iPhone: SimPhone, from start: Date, for time: TimeInterval) -> Bool {
    let monitor = SimLock(iPhone)
    var now = start
    while let call = iPhone.nextCall(after: now), call.at < start + time {
      iPhone.set { $0.ticks += call.at.timeIntervalSince(now) }
      now = call.at
      monitor.wake(.timer(call.name, isStart: call.isStart), at: now)
    }
    return !iPhone.isShut
  }

  private struct After {
    var iPhone: SimPhone
    /// Each call from the moment they were shut again until they were open.
    var whileShut: [Pace.Call]
    /// The iPhone as it was if the app ended that many calls after Screen Time answered again.
    var remains: SimPhone?
  }

  /// Screen Time is stuck and they're let out. Then it answers again, and takes their timer last of all.
  private func out(_ way: LockCommand, endsAfter left: Int? = nil) async throws -> After {
    let someone = try await night()
    let (iPhone, host): (SimPhone, AppHost) = (someone.iPhone, someone.host)
    let time = HeldLookTests.MadeUpTime()
    someone.countdown = time.countdown
    iPhone.startCounting()
    iPhone.stick(.screenTime)
    _ = await host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    // A page has Screen Time asked too. It's the lock's own look that has to be stuck.
    await Someone.until { iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    try await Task.sleep(for: .milliseconds(100))
    let out = Task { _ = await host.carryOut(.send(.lock(way))) }
    await Someone.until { !time.limits.isEmpty }
    time.goesBy(.seconds(1))
    await Someone.until { !iPhone.isShut }
    try #require(!iPhone.isShut)
    iPhone.pace.withLock {
      ($0.slowTimer, $0.whileShut, $0.left) = ("wayout.", [], left)
      $0.stuck = []
    }
    try await Task.sleep(for: .milliseconds(100))
    iPhone.pace.withLock { $0.slowTimer = nil }
    await out.value
    await host.settled()
    await Someone.until { !host.isLockSilent }
    let (whileShut, remains) = iPhone.pace.withLock { ($0.whileShut ?? [], $0.remains) }
    #expect(!iPhone.isShut)
    return After(iPhone: iPhone, whileShut: whileShut, remains: remains)
  }

  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp])
  func theyStayOpenWhileIPhoneTakesTheTimer(_ way: LockCommand) async throws {
    let calls = try await out(way).whileShut
    let sum = calls.reduce(0) { $0 + $1.milliseconds }
    #expect(calls.isEmpty, "shut for \(sum) ms, \(calls.count) calls: \(calls.map(\.rawValue))")
  }

  /// The app ends in between.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp])
  func theyOpenAlsoWhenTheAppEnds(_ way: LockCommand) async throws {
    let lasts: TimeInterval = way == .unlockForHelp ? 3500 : 270
    var shut: [String] = []
    var ends = 0
    for left in 0..<10 {
      guard let remains = try await out(way, endsAfter: left).remains else { break }
      ends += 1
      let now = try #require(
        remains.calendar.date(bySettingHour: 23, minute: 45, second: 0, of: Someone().now))
      let isOpenLater = isOpen(remains.asItIs(), from: now, for: lasts)
      let again = Someone(on: remains.asItIs())
      again.now = now + 30
      await again.launch()
      await again.host.settled()
      guard remains.isShut || !isOpenLater || again.iPhone.isShut else { continue }
      func word(_ isShut: Bool) -> String { isShut ? "shut" : "open" }
      let timers = remains.state.withLock { $0.timers.keys.filter { $0.hasPrefix("wayout.") } }
      shut.append(
        "\(left) calls later: \(word(remains.isShut)), at the end \(word(!isOpenLater)), "
          + "opened again \(word(again.iPhone.isShut)), \(timers.count) timer")
    }
    #expect(ends > 0)
    #expect(shut.isEmpty, "\(shut.count) of \(ends): \(shut.joined(separator: "\n"))")
  }

  /// The same with the monitor's look, held at each of its calls while the app lets them out. A call that was
  /// on its way by then can still shut one shield, and the very next one opens it, 5 milliseconds later. If
  /// iPhone stops the monitor right in between, the next look opens apps, the app's or the monitor's,
  /// whichever comes first. At worst that's when their five minutes are over: nobody opened the app,
  /// tapped a button on a locked app or came to a place.
  @Test func theMonitorsLookLeavesThemOpen() async throws {
    let before = try await night()
    let now = before.now
    let name = try #require(before.iPhone.nextCall(after: now)?.name)
    var shut: [String] = []
    var isOver = false
    for step in 0..<200 where !isOver {
      for left in [nil] + (0..<12).map(Optional.init) {
        let iPhone = before.iPhone.asItIs()
        iPhone.pace.withLock { $0.goesOn = step }
        let isBack = Mutex(false)
        let look = Task.detached {
          SimLock(iPhone).wake(.timer(name, isStart: true), at: now)
          isBack.withLock { $0 = true }
        }
        await Someone.until { iPhone.pace.withLock { $0.isHeld } || isBack.withLock { $0 } }
        guard iPhone.pace.withLock({ $0.isHeld }) else {
          isOver = true
          break
        }
        let end = await SimStart(iPhone, rest: PretendStart(Phone())).openAnyway(
          .unlock(.urgent), at: now, in: iPhone.calendar)
        try #require(end != nil && !iPhone.isShut)
        iPhone.pace.withLock { ($0.isHeld, $0.left) = (false, left) }
        await look.value
        let (held, since, remains) = iPhone.pace.withLock { ($0.held, $0.since, $0.remains) }
        let shutCalls = since.filter(\.wasShut).map(\.call)
        let time = shutCalls.reduce(0) { $0 + $1.milliseconds }
        let isOnItsWay = held == .screenTime && since.first?.wasShut == true
        guard time > 0 || remains?.isShut == true else { break }
        if left == nil {
          if !isOnItsWay || shutCalls != [.shield] { shut.append("step \(step): \(time) ms") }
        } else if let remains, remains.isShut {
          if !isOnItsWay || left != 0 {
            shut.append("step \(step), stopped \(left ?? 0) calls later")
          }
          let again = Someone(on: remains.asItIs())
          again.now = now + 30
          await again.launch()
          await again.host.settled()
          if again.iPhone.isShut { shut.append("step \(step), the app is opened again") }
          SimLock(remains).wake(.place, at: now + 30)
          if remains.isShut { shut.append("step \(step), the monitor looks again") }
        }
        #expect(!iPhone.isShut)
      }
    }
    #expect(shut.isEmpty, "\(shut.joined(separator: "\n"))")
  }
}
