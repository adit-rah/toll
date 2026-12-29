import Foundation
import Promises
import Synchronization
import Testing

@testable import LockRules
@testable import Start

/// "I'm up" at 6:30, half an hour before the unlock time, and the lock doesn't answer. Next to it, the same
/// on an iPhone whose lock does.
@MainActor @Suite(.serialized, .oneAtATime) struct UpBreakerTests {
  struct Morning: Sendable, CustomTestStringConvertible {
    var day: (Int, Int)?
    var late: TimeInterval
    var testDescription: String {
      "work at \(day.map { "\($0.0):\($0.1)" } ?? "no time"), \(Int(late)) s late"
    }
  }
  nonisolated static let mornings: [Morning] = [nil, (6, 33), (6, 50), (7, 10)].flatMap { day in
    [30.0, 240, 400, 1500].map { Morning(day: day, late: $0) }
  }

  private func morning(_ day: (Int, Int)?) async throws -> Someone {
    let someone = await Someone.ready("tonight")
    if let day {
      let work = DaytimeLock(
        id: UUID(), name: "Work", weekdays: Set(1...7), from: TimeOfDay(day.0, day.1),
        to: TimeOfDay(9, 0))
      _ = await someone.host.carryOut(.send(.lock(.saveDaytime(work))))
      await someone.host.settled()
    }
    someone.wait(till: 6, 30)
    await someone.front()
    await someone.host.settled()
    try #require(someone.iPhone.isShut)
    return someone
  }

  /// iPhone's timers, in another program that can have the lock's file.
  private func timers(_ someone: Someone, for time: TimeInterval) {
    let (monitor, end) = (SimLock(someone.iPhone), someone.now + time)
    while let call = someone.iPhone.nextCall(after: someone.now), call.at <= end {
      someone.iPhone.set { $0.ticks += call.at.timeIntervalSince(someone.now) }
      someone.now = call.at
      monitor.wake(.timer(call.name, isStart: call.isStart), at: call.at)
    }
    someone.iPhone.set { $0.ticks += end.timeIntervalSince(someone.now) }
    someone.now = end
  }

  private func stuckAndUp(_ someone: Someone) async {
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    _ = await someone.host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    _ = await someone.host.carryOut(.send(.lock(.imUp)))
  }

  /// Shut or open every ten minutes until 10:00.
  private func rest(_ someone: Someone) -> [Bool] {
    var all: [Bool] = []
    let end = someone.iPhone.calendar.date(bySettingHour: 10, minute: 0, second: 0, of: someone.now)
    while let end, someone.now < end {
      timers(someone, for: 600)
      all.append(someone.iPhone.isShut)
    }
    return all
  }

  @Test(arguments: mornings) func aLateAnswerEndsAsAQuickOne(_ morning: Morning) async throws {
    let quick = try await self.morning(morning.day)
    let slow = try await self.morning(morning.day)
    _ = await quick.host.carryOut(.send(.lock(.imUp)))
    await quick.host.settled()
    await stuckAndUp(slow)
    #expect(!quick.iPhone.isShut && !slow.iPhone.isShut)
    var shut: [Int] = []
    for minute in 1...Int(max(60, morning.late) / 60) {
      timers(quick, for: morning.late < 60 ? morning.late : 60)
      timers(slow, for: morning.late < 60 ? morning.late : 60)
      if slow.iPhone.isShut, !quick.iPhone.isShut { shut.append(minute) }
    }
    #expect(shut.isEmpty, "shut again while nobody answers, at minute \(shut)")
    slow.iPhone.stick()
    await slow.host.settled()
    await Someone.until { !slow.host.isLockSilent }
    await slow.host.settled()
    // Open for five minutes at least, also when their day has begun to lock.
    if morning.late >= 300 { #expect(slow.iPhone.isShut == quick.iPhone.isShut, "right after") }
    #expect(slow.status.isLocked == slow.iPhone.isShut, "the page")
    #expect(rest(slow) == rest(quick))
  }

  /// The app ends before the lock has heard it. They're up, so nothing locks again before their day does.
  @Test(arguments: [false, true]) func anAppThatEndsLeavesThemUp(_ isOpened: Bool) async throws {
    let quick = try await morning(nil)
    let slow = try await morning(nil)
    _ = await quick.host.carryOut(.send(.lock(.imUp)))
    await quick.host.settled()
    await stuckAndUp(slow)
    let iPhone = slow.iPhone.asItIs()
    slow.iPhone.stick()
    iPhone.stick()
    let next = Someone(on: iPhone)
    next.now = slow.now
    if isOpened { await next.launch() }
    timers(quick, for: 60)
    timers(next, for: 60)
    #expect(rest(next) == rest(quick))
  }

  /// Hours before the unlock time the lock says it's too early. One that says nothing isn't a way around it
  /// that costs nothing: it's counted as a way out.
  @Test func atThreeInTheMorningItsAWayOutLikeAnyOther() async throws {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 3)
    await someone.front()
    await someone.host.settled()
    await stuckAndUp(someone)
    try #require(!someone.iPhone.isShut)
    timers(someone, for: 30)
    someone.iPhone.stick()
    await someone.host.settled()
    await Someone.until { !someone.host.isLockSilent }
    #expect(someone.start.lockPart.book.note?.urgent == 1)
    timers(someone, for: 400)
    #expect(someone.iPhone.isShut)
  }
}
