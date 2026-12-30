import Foundation
import Promises
import StageRules
import Testing

@testable import Start

/// Someone taps, or closes the app, before iPhone has answered anything.
@MainActor @Suite(.serialized) struct FirstSecondBreakerTests {
  nonisolated static let rules = LockCommand.setRules(NightRules(unlocksAWeek: 5))

  /// Opened, with a page there, and iPhone hasn't answered.
  private func opened(
    hour: Int = 20, _ change: (Someone) -> Void = { _ in }
  ) async -> (Someone, Task<Void, Never>) {
    let before = await Someone.ready("tonight", hour: hour)
    before.iPhone.set { $0.notificationsAllowed = true }
    await before.front()
    await before.host.settled()
    let someone = Someone(on: before.iPhone.asItIs())
    someone.now = before.now
    someone.quiet = .milliseconds(600)
    someone.iPhone.set { $0.holdsAnswers = true }
    change(someone)
    let opening = Task { await someone.launch() }
    await Someone.until { someone.host?.isKnown == true }
    return (someone, opening)
  }

  @Test(arguments: [LockCommand.skipTonight, rules, .lockNow(from: .app)], [false, true])
  func aTapBeforeTheAnswersStays(_ command: LockCommand, _ isClosed: Bool) async {
    let (someone, opening) = await opened()
    let began = ContinuousClock.now
    let failed = await someone.host.carryOut(.send(.lock(command)))
    #expect(failed == nil, "\(String(describing: failed))")
    #expect(ContinuousClock.now - began < .seconds(1))
    let after = someone.host.snapshot()
    // Closed once what they asked is done or written down, however long that takes.
    if isClosed { await someone.host.settled() }
    let next = isClosed ? await reopened(someone) : someone
    someone.iPhone.set { $0.holdsAnswers = false }
    await opening.value
    await next.host.settled()
    let now = next.host.snapshot()
    #expect(now.lock.state == after.lock.state)
    #expect(now.rules == after.rules)
    #expect(now.lock.skippedToday == after.lock.skippedToday)
  }

  private func reopened(_ someone: Someone) async -> Someone {
    let iPhone = someone.iPhone.asItIs()
    iPhone.set { $0.holdsAnswers = false }
    iPhone.stick()
    let next = Someone(on: iPhone)
    next.now = someone.now
    await next.launch()
    return next
  }

  /// They answer one of iPhone's questions, and its window closing brings the app to the front again, all
  /// before the first answers are in.
  @Test func anAnswerBeforeTheAnswersStays() async {
    let (someone, opening) = await opened { $0.iPhone.set { $0.notificationsAllowed = nil } }
    _ = await someone.host.carryOut(.ask(.notifications))
    someone.iPhone.set { $0.notificationsAllowed = true }
    #expect(someone.host.recentLook().allowed[.notifications] == true)
    let again = Task { await someone.host.refresh() }
    try? await Task.sleep(for: .milliseconds(100))
    someone.iPhone.set { $0.holdsAnswers = false }
    await opening.value
    await again.value
    await someone.host.settled()
    #expect(someone.host.snapshot().allowed[.notifications] == true)
    #expect(await reopened(someone).host.snapshot().allowed[.notifications] == true)
  }

  enum Trouble: CaseIterable { case stuck, full, sealed }

  /// The disk is no good while it opens, and something is chosen. Once it's well again, so is the app.
  @Test(arguments: Trouble.allCases)
  func theDiskIsNoGoodWhileItOpens(_ trouble: Trouble) async {
    let (someone, opening) = await opened {
      switch trouble {
      case .stuck: $0.iPhone.stick(.save)
      case .full: $0.iPhone.set { $0.isFull = true }
      case .sealed: $0.iPhone.set { $0.isFolderSealed = true }
      }
    }
    someone.iPhone.set { ($0.holdsAnswers, $0.isFull, $0.isFolderSealed) = (false, false, false) }
    someone.iPhone.stick()
    await opening.value
    await someone.host.settled()
    await someone.front()
    await someone.host.settled()
    #expect(someone.host.isKnown)
    #expect(someone.host.snapshot().allowed[.notifications] == true)
    _ = await someone.host.carryOut(.send(.lock(Self.rules)))
    await someone.host.settled()
    let next = await reopened(someone)
    #expect(next.host.snapshot().rules.unlocksAWeek == 5)
    #expect(next.host.snapshot().allowed[.notifications] == true)
  }

  /// iPhone's answers never come. After a while nobody waits, and nothing is wrong about the lock.
  @Test func theAnswersNeverCome() async {
    let (someone, opening) = await opened {
      try? FileManager.default.removeItem(
        at: $0.iPhone.folder.appendingPathComponent("phone-said.json"))
    }
    let began = ContinuousClock.now
    await opening.value
    #expect(ContinuousClock.now - began < .seconds(8))
    let state = someone.status.state
    someone.iPhone.set { $0.holdsAnswers = false }
    await someone.host.settled()
    await Someone.until { someone.host.snapshot().allowed[.notifications] == true }
    #expect(someone.status.state == state)
    #expect(someone.host.snapshot().allowed[.notifications] == true)
  }

  /// What was asked of the lock and left over, by a version that didn't say which it was, by one that was
  /// updated since, and by this one. Only an older one that was opened in between makes it old.
  @Test(arguments: [nil, "2", "1", "9", "10", "2.0"] as [String?], ["2", "1", "9.1", "10", ""])
  func whatWaitedForTheLockIsDoneAfterAnUpdate(_ by: String?, _ before: String) async {
    let first = await Someone.ready("tonight", hour: 14)
    first.start.asked?.write(LockAsked([.init(Self.rules, at: first.now)], openedBy: by))
    first.iPhone.set { $0.openedBefore = before }
    let next = await first.reopened()
    let olderSince = ["2": ["1"], "2.0": ["1"], "9": ["1", "2"], "10": ["1", "2", "9.1"]]
    let isOlder = by.flatMap { olderSince[$0] }?.contains(before) == true
    #expect((next.host.snapshot().rules.unlocksAWeek == 5) == !isOlder)
    let left = next.start.asked?.read()
    if case .value(let left) = left { #expect(left.all.isEmpty) }
  }

  /// They tapped, the app was updated, and its first opening ends while the lock is still stuck. The one
  /// after that still knows what they asked, as it does with a file that names no version.
  @Test(arguments: [nil, "1"])
  func anUpdateWhoseFirstOpeningEndsEarlyLosesNothing(_ by: String?) async {
    let before = await Someone.ready("tonight", hour: 14)
    before.start.asked?.write(LockAsked([.init(Self.rules, at: before.now)], openedBy: by))
    let first = Someone(on: before.iPhone.asItIs())
    first.now = before.now
    first.iPhone.set { $0.openedBefore = "1" }
    first.iPhone.startCounting()
    first.iPhone.stick(.lockWait)
    let opening = Task { await first.launch() }
    // What was asked is seen to before the lock is asked for anything.
    await Someone.until { first.iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    #expect(first.iPhone.pace.withLock { $0.count(.lockWait) } > 0)
    let next = Someone(on: first.iPhone.asItIs())
    first.iPhone.stick()
    await opening.value
    next.now = before.now
    next.iPhone.stick()
    next.iPhone.set { $0.openedBefore = "2" }
    await next.launch()
    await next.host.settled()
    #expect(next.host.snapshot().rules.unlocksAWeek == 5, "What they asked is gone")
  }

  /// An older version was there in between, and this one's first opening after it ends while the lock is
  /// stuck. What they asked before that is as old at the next.
  @Test func whatIsOldStaysOldWhenAnOpeningEndsEarly() async {
    let before = await Someone.ready("tonight", hour: 14)
    before.start.asked?.write(LockAsked([.init(Self.rules, at: before.now)], openedBy: "2"))
    let first = Someone(on: before.iPhone.asItIs())
    first.now = before.now
    first.iPhone.set { $0.openedBefore = "1" }
    first.iPhone.stick(.lockWait)
    let opening = Task { await first.launch() }
    // What's old is cleared away before anything else, on the disk.
    let file = first.iPhone.folder.appendingPathComponent("asked.json")
    await Someone.until { !FileManager.default.fileExists(atPath: file.path) }
    let next = Someone(on: first.iPhone.asItIs())
    first.iPhone.stick()
    await opening.value
    next.now = before.now
    next.iPhone.stick()
    next.iPhone.set { $0.openedBefore = "2" }
    await next.launch()
    await next.host.settled()
    #expect(next.host.snapshot().rules.unlocksAWeek != 5, "What they asked came back")
  }
}
