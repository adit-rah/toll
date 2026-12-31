import Foundation
import Promises
import Testing

@testable import Start

extension Countdown {
  /// It never runs out. A made-up life has its own clock, and what the app gives up on after a second would
  /// otherwise go by how busy the computer is.
  static let standsStill = Countdown { _, _ in }
}

/// Everything someone does in `life`, and the app gives up on nothing because a busy computer was slow.
/// The order in which the app's own work gets done can still differ from one run to the next.
@MainActor func byItsOwnClock<T: Sendable>(_ life: @MainActor () async -> T) async -> T {
  await Countdown.$current.withValue(.standsStill) { await life() }
}

/// A lock that's late, and what someone chose.
@MainActor @Suite(.serialized) struct LifeClockTests {
  private func lockedForTheNight(_ countdown: Countdown? = nil) async -> Someone {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 23, 45)
    if let countdown { someone.countdown = countdown }
    await someone.launch()
    await someone.host.settled()
    return someone
  }

  /// Two minutes or more for each life, so only when asked for: `SLOW=1 SEED=6 swift test --filter
  /// LifeClockTests`. Where the two part, someone who taps the same sees something else on a slow iPhone.
  @Test(.enabled(if: ProcessInfo.processInfo.environment["SLOW"] != nil))
  func theSameLifeOnASlowIPhone() async {
    let seed = UInt64(ProcessInfo.processInfo.environment["SEED"] ?? "") ?? 1
    var lives: [[String]] = []
    for pace in [Pace.Speed.atOnce, .asOnAnIPhone] {
      var steps: [String] = []
      _ = await byItsOwnClock { await live(seed: seed, pace) { steps.append($0) } }
      lives.append(steps)
    }
    let parts = zip(lives[0], lives[1]).filter { $0 != $1 }
    if let (fast, slow) = parts.first { print("AT ONCE \(fast)\nSLOW \(slow)") }
    #expect(parts.isEmpty && lives[0].count == lives[1].count, "seed \(seed), \(parts.count) steps")
  }

  /// A busy computer held the lock for over a second, and a life said that the apps someone chose had
  /// changed. Until the lock answers, a page knows no number.
  @Test func aLifeWaitsForALateLock() async throws {
    let (late, after) = await byItsOwnClock {
      let someone = await lockedForTheNight()
      let iPhone = someone.iPhone
      iPhone.stick(.lockWait)
      DispatchQueue.global().asyncAfter(deadline: .now() + 1.5) { iPhone.stick() }
      _ = await someone.host.carryOut(.send(.lock(.unlockForHelp)))
      let late = someone.kept
      await someone.launch()
      return (late, someone.kept)
    }
    #expect(after.apps == 3)
    #expect(late == after)
  }

  /// The app is closed before the lock has answered. The page said that it can't read the lock, apps are
  /// open, and everything someone chose is there at the next opening.
  @Test func closedBeforeTheLockAnswersNothingChosenIsLost() async throws {
    let time = HeldLookTests.MadeUpTime()
    let someone = await lockedForTheNight(time.countdown)
    try #require(someone.iPhone.isShut)
    let chosen = someone.kept
    someone.iPhone.stick(.lockWait)
    let host: AppHost = someone.host
    let help = Task { await host.carryOut(.send(.lock(.unlockForHelp))) }
    await Someone.until { !time.limits.isEmpty }
    time.goesBy(.seconds(1))
    _ = await help.value
    #expect(host.isLockSilent && someone.status.state == .broken(.filesUnusable))
    #expect(!someone.iPhone.isShut)

    let next = await someone.reopened()
    #expect(next.kept == chosen && chosen.apps == 3)
    #expect(!next.iPhone.isShut)
    someone.iPhone.stick()
    await someone.host.settled()
  }
}
