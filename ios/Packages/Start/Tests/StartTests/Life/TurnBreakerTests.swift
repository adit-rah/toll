import Foundation
import Promises
import StageRules
import Testing

@testable import Start

/// The page has turned and what was tapped is still being done, when something goes wrong.
@MainActor @Suite(.serialized) struct TurnBreakerTests {
  // MARK: Closed while the lock doesn't answer

  @Test func whatIsTappedWhileTheLockIsStuckIsWrittenDown() async {
    let someone = await Someone.ready("unlocks")
    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    await someone.act(.choose("unlocks", "5"))
    await someone.act(.tap("save"))
    // The first is written down, and the lock has been asked.
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    someone.open(PageID("lock-times"))
    await someone.act(.time("lock", TimeOfDay(23, 15)))
    await someone.act(.tap("save"))
    let shown = someone.host.snapshot().usual
    // Written as one list, so with the times in it the rules are there too.
    await Someone.until { someone.onDisk("asked.json", has: "setUsual") }
    let next = await someone.reopened()
    someone.iPhone.stick()
    #expect(next.host.snapshot().rules.unlocksAWeek == 5)
    #expect(next.host.snapshot().usual == shown)
  }

  /// "Lock now" waits for the lock. What's changed on another page meanwhile only needs the disk.
  @Test func aPlanChangedWhileLockNowIsStuckReachesTheDisk() async throws {
    let someone = await Someone.ready("lock-now")
    let before = someone.dims
    someone.iPhone.stick(.lockWait)
    let host: AppHost = someone.host
    let lock = Task { await host.carryOut(together: [.send(.lock(.lockNow(from: .app)))]) }
    try await Task.sleep(for: .milliseconds(50))
    someone.open(PageID("change-dimLights"))
    await someone.act(.time("time", TimeOfDay(21, 45)))
    await someone.act(.tap("save"))
    let shown = someone.dims
    try #require(shown != before)
    await Someone.until { someone.dimsOnDisk(TimeOfDay(21, 45)) }
    let next = await someone.reopened()
    someone.iPhone.stick()
    _ = await lock.value
    #expect(next.dims == shown)
  }

  // MARK: A late no

  /// The disk is full for a moment, and the lock says no to something the plan knows nothing of.
  @Test func aLateNoAboutTheRulesLeavesThePlanAlone() async throws {
    let someone = await Someone.ready("change-dimLights")
    await someone.act(.time("time", TimeOfDay(21, 45)))
    await someone.act(.tap("save"))
    await someone.host.settled()
    let chosen = someone.dims
    someone.open(PageID("unlocks"))
    await refuse(someone) {
      await someone.act(.choose("unlocks", "5"))
      await someone.act(.tap("save"))
    }
    #expect(someone.host.snapshot().rules.unlocksAWeek != 5)
    #expect(someone.dims == chosen)
  }

  /// Two taps, and only the first can't be done.
  @Test func aLateNoDoesNotTakeTheNextTapWithIt() async throws {
    let someone = await Someone.ready("lock-times")
    await refuse(someone) {
      await someone.act(.time("lock", TimeOfDay(23, 15)))
      await someone.act(.tap("save"))
      someone.open(PageID("change-dimLights"))
      await someone.act(.time("time", TimeOfDay(21, 45)))
      await someone.act(.tap("save"))
    }
    #expect(someone.dims == TimeOfDay(21, 45))
  }

  /// Does what's in `taps` with the lock stuck, and then has the lock find no room.
  private func refuse(_ someone: Someone, _ taps: () async -> Void) async {
    someone.iPhone.stick(.lockWait)
    await taps()
    var isHeard = false
    someone.host.changed = { isHeard = true }
    someone.iPhone.set { $0.isFull = true }
    someone.iPhone.stick()
    await Someone.until { isHeard }
    #expect(isHeard)
    someone.iPhone.set { $0.isFull = false }
    await someone.host.settled()
  }

  /// A shortcut, a widget's button and whatever else wakes the app work on a host of their own, with the
  /// same parts. The one that's on screen is still the one that hears.
  @Test(arguments: [true, false]) func aLateNoIsHeardAfterAShortcutOrAWake(_ isWake: Bool) async {
    let someone = await Someone.ready("unlocks")
    let now = someone.now
    let calendar = someone.iPhone.calendar
    do {
      let outside = AppHost(
        someone.host.starter, phone: Quiet(), keepers: [], clock: { now }, calendar: { calendar })
      if isWake {
        await outside.wake()
      } else {
        _ = await outside.carryOut(fromOutside: .lock(.skipTonight))
      }
    }
    await refuse(someone) {
      await someone.act(.choose("unlocks", "5"))
      await someone.act(.tap("save"))
    }
    let read = someone.host.snapshot()
    #expect(read.facts.value(FactKey<LockAnswer.Refusal>("lock.refused"), at: read.now) != nil)
  }

  /// Wherever they are when it comes, the page says so.
  @Test(arguments: ["tonight", "settings", "lock-times", "night-lock"])
  func aLateNoIsSaidOnThePageTheyAreOn(_ page: String) async {
    let someone = await Someone.ready("unlocks")
    await someone.act(.choose("unlocks", "5"))
    await refuse(someone) {
      await someone.act(.tap("save"))
      someone.open(PageID(page))
    }
    let told = Set(someone.page?.shown ?? [])
    someone.wait(minutes: 2)
    let after = Set(someone.page?.shown ?? [])
    #expect(!told.isSubset(of: after))
  }

  // MARK: Tonight won't lock

  /// iPhone takes no new timer, so nothing locks at the new time. The page had said that it does.
  @Test func newTimesThatWontLockAreSaidAtOnce() async throws {
    let someone = await Someone.ready("lock-times")
    await someone.act(.time("lock", TimeOfDay(23, 15)))
    var isHeard = false
    someone.host.changed = { isHeard = true }
    someone.iPhone.stick(.lockWait)
    await someone.act(.tap("save"))
    let atOnce = someone.host.snapshot().lock
    someone.iPhone.set { $0.takesNoTimer = true }
    someone.iPhone.stick()
    await someone.host.settled()
    try await Task.sleep(for: .milliseconds(200))
    let done = someone.host.snapshot().lock
    try #require(done.state == .broken(.timersRefused) && atOnce.state == .open)
    #expect(isHeard)
  }

  // MARK: Order

  /// Two taps on the same line that reach the app together, as after a moment it was busy. Neither is
  /// waited for, as on the stage.
  @Test func theLastOfTwoTapsWins() async {
    let someone = await Someone.ready("tonight")
    let host: AppHost = someone.host
    var wrong = 0
    for round in 0..<100 {
      let times = [TimeOfDay(21, 0), TimeOfDay(21, 30 + round % 2 * 5)]
      let all = times.map { time in
        Task {
          _ = await host.carryOut(together: [.send(.plan(.setLine(.dimLights, time, ends: nil)))])
        }
      }
      for one in all { await one.value }
      if someone.dims != times.last { wrong += 1 }
    }
    #expect(wrong == 0)
  }

  // MARK: A way out

  /// A command waits for a Screen Time that never answers. "It's urgent" doesn't wait with it.
  /// No time goes by for the app until it says how long it waits for the lock.
  @Test(.timeLimit(.minutes(3))) func urgentOpensAppsWhileAnotherCommandIsStuck() async throws {
    let someone = await Someone.ready("tonight")
    let time = HeldLookTests.MadeUpTime()
    someone.countdown = time.countdown
    someone.wait(till: 23, 45)
    await someone.launch()
    await someone.host.settled()
    try #require(someone.iPhone.isShut)
    someone.iPhone.startCounting()
    someone.iPhone.stick(.screenTime)
    let host: AppHost = someone.host
    _ = await host.carryOut(.send(.lock(.setRules(NightRules(unlocksAWeek: 5)))))
    await Someone.until { someone.iPhone.pace.withLock { $0.count(.screenTime) } > 0 }
    let out = Task { _ = await host.carryOut(.send(.lock(.unlock(.urgent)))) }
    await Someone.until { !time.limits.isEmpty }
    #expect(time.limits == [.seconds(1)])
    time.goesBy(.seconds(1))
    await Someone.until { !someone.iPhone.isShut }
    #expect(!someone.iPhone.isShut)
    someone.iPhone.stick()
    await out.value
  }
}

private struct Quiet: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func chooseApps(_ question: SystemQuestion) async -> AppChoice? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

extension Someone {
  /// Setup is over, everything is on the disk, and this page is open.
  static func ready(_ page: String, hour: Int = 20) async -> Someone {
    let someone = Someone(hour: hour)
    someone.quiet = .seconds(60)
    await someone.setUpAtOnce()
    await someone.host.settled()
    someone.open(PageID(page))
    return someone
  }

  /// Comes back once `isSo`, or after a while.
  static func until(_ isSo: () -> Bool) async {
    for _ in 0..<400 where !isSo() { try? await Task.sleep(for: .milliseconds(5)) }
  }

  /// On the disk itself: the app's own reading also knows what still waits to be written.
  func onDisk(_ file: String, has words: String) -> Bool {
    let url = iPhone.folder.appendingPathComponent(file)
    return (try? String(contentsOf: url, encoding: .utf8))?.contains(words) ?? false
  }
  func dimsOnDisk(_ time: TimeOfDay) -> Bool {
    let minutes = time.hour * 60 + time.minute
    return onDisk("plan.json", has: #""own":{"dimLights":{"time":{"minutes":\#(minutes)}}}"#)
  }

  /// The app killed now, and opened again on an iPhone that answers.
  func reopened() async -> Someone {
    let next = Someone(on: iPhone.asItIs())
    next.iPhone.stick()
    next.now = now
    await next.launch()
    await next.host.settled()
    return next
  }

  var dims: TimeOfDay? {
    host.snapshot().plan?.lines.first { $0.kind == .dimLights }?.time
  }
}
