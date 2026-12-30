import Foundation
import Pages
import Promises
import Testing

@testable import SetupPages
@testable import Start

/// The app gone at each point between a tap and the last of what it asked for. The next opening ends up
/// where the tap had it, or where it was when nothing had been written down yet, and never in between.
@MainActor @Suite(.serialized) struct ClosedInBetweenTests {
  struct Outcome: Equatable {
    var kept: Kept
    var span: Span?
    var state: LockState
    var timers: [String]
    var plan: [String]
  }

  private func outcome(_ someone: Someone) -> Outcome {
    let status = someone.start.lockPart.status(at: someone.now)
    return Outcome(
      kept: someone.kept, span: status.span, state: status.state,
      timers: someone.iPhone.state.withLock { $0.timers.keys.sorted() },
      plan: someone.host.snapshot().plan?.lines.map { "\($0.kind) \($0.time?.minutes ?? -1)" } ?? []
    )
  }

  /// Every way it can end, from the app gone before the first thing was written to not gone at all.
  private func endings(
    _ ready: () async -> Someone, _ taps: [PageInput]
  ) async -> [(kept: Outcome, page: PageID)] {
    var all: [(Outcome, PageID)] = []
    for count in 0..<80 {
      let someone = await ready()
      someone.iPhone.pace.withLock { $0.left = count }
      for tap in taps { await someone.act(tap) }
      await someone.host.settled()
      let remains = someone.iPhone.pace.withLock { pace in
        defer { pace.left = nil }
        return pace.remains
      }
      let next = Someone(on: remains ?? someone.iPhone)
      next.now = someone.now
      await next.launch()
      await next.host.settled()
      all.append((outcome(next), next.pageID))
      if remains == nil { return all }
    }
    Issue.record("a tap that never ends")
    return all
  }

  private func ready(_ page: String, _ before: [PageInput] = []) async -> Someone {
    let someone = Someone()
    someone.quiet = .seconds(60)
    await someone.setUpAtOnce()
    someone.open(PageID(page))
    for input in before { await someone.act(input) }
    await someone.host.settled()
    return someone
  }

  @Test(arguments: [
    TryTap("lock-times", .time("lock", TimeOfDay(23, 15)), .tap("save")),
    TryTap("unlocks", .choose("unlocks", "5"), .tap("save")),
    TryTap("pause", .choose("pause", "week")), TryTap("skip-tonight", .tap("skip-now")),
    TryTap("lock-later", .choose("later", "10")),
    TryTap("change-dimLights", .time("time", TimeOfDay(21, 45)), .tap("save")),
  ]) func aChangeIsMadeWholeOrNotAtAll(_ tap: TryTap) async throws {
    let last = try #require(tap.inputs.last)
    let before = outcome(await ready(tap.page, tap.inputs.dropLast()))
    let all = await endings({ await ready(tap.page, tap.inputs.dropLast()) }, [last])
    let after = try #require(all.last).kept
    #expect(before != after && all.count > 1)
    for (count, ending) in all.enumerated() {
      #expect(ending.kept == before || ending.kept == after, "gone after \(count)")
    }
    // It isn't lost once it's written down, which is the first thing done.
    #expect(all.dropFirst(2).allSatisfy { $0.kept == after })
  }

  @Test func theEndOfSetupIsMadeWholeOrNotAtAll() async throws {
    let start = try #require(Someone.wholeSetup.firstIndex(of: .tap("start")))
    func atTheEnd() async -> Someone {
      let someone = Someone()
      someone.quiet = .seconds(60)
      await someone.launch()
      for input in Someone.wholeSetup[..<start] { await someone.act(input) }
      await someone.host.settled()
      return someone
    }
    let all = await endings(atTheEnd, [.tap("start")])
    let after = try #require(all.last)
    #expect(after.kept.span != nil && after.kept.kept.usual != nil)
    for (count, ending) in all.enumerated() {
      // Either they tap Start again, or all of it is there.
      let isAtStart = ending.page.rawValue == "setup-plan"
      #expect(isAtStart || ending.kept == after.kept, "gone after \(count): \(ending)")
    }
    #expect(all.count { $0.page.rawValue == "setup-plan" } < 5)
  }

  /// It opens the lock setup held, says when it locks and how. That's one change, and one wait for it.
  @Test func theEndOfSetupAsksTheLockOnce() async {
    let someone = Someone()
    await someone.launch()
    for input in Someone.wholeSetup.prefix(while: { $0 != .tap("start") }) {
      await someone.act(input)
    }
    await someone.host.settled()
    someone.iPhone.startCounting()
    await someone.act(.tap("start"))
    await someone.host.settled()
    let asked = someone.iPhone.pace.withLock { $0.count(.lockWait) }
    #expect(asked == 1)
    let now = someone.host.snapshot().now
    #expect(someone.start.lockPart.status(at: now).span != nil)
  }

  /// Two taps close together: both are answered, in order, and the lock is changed once.
  @Test func twoQuickTapsAreOneChange() async throws {
    let someone = await ready("unlocks")
    someone.iPhone.setPace(.never)
    await someone.act(.choose("unlocks", "5"))
    await someone.act(.tap("save"))
    someone.open(PageID("unlocks"))
    await someone.act(.choose("unlocks", "1"))
    await someone.act(.tap("save"))
    #expect(someone.host.snapshot().rules.unlocksAWeek == 1)
    someone.iPhone.startCounting()
    someone.iPhone.setPace(.atOnce)
    await someone.host.settled()
    #expect(someone.start.lockPart.rules().unlocksAWeek == 1)
    #expect(someone.iPhone.pace.withLock { $0.count(.lockWait) } <= 1)
  }

  /// Something else opened the apps after they locked. The page goes by the lock's file, and is put right as
  /// soon as the phone has said so, not at the next look of the clock.
  @Test func aPageThatWasWrongIsDrawnAgainAtOnce() async {
    let someone = Someone()
    await someone.setUpAtOnce()
    await someone.host.settled()
    someone.wait(till: 23, 59)
    someone.iPhone.set { $0.shields = [] }
    var isTold = false
    someone.host.changed = { isTold = true }
    let first = someone.host.snapshot().lock
    #expect(first.isLocked)
    for _ in 0..<400 where !isTold { try? await Task.sleep(for: .milliseconds(5)) }
    #expect(isTold && someone.host.snapshotForPage().lock.state != first.state)
  }

  /// The disk filled up after the page had turned. They're told where they are now, and nothing says
  /// that it's done.
  @Test func aLateNoIsSaidOnWhateverPageTheyAreOn() async {
    let someone = await ready("lock-times", [.time("lock", TimeOfDay(23, 15))])
    let before = someone.host.snapshot().usual
    someone.iPhone.setPace(.never)
    await someone.act(.tap("save"))
    #expect(someone.host.snapshot().usual != before)
    someone.open(.tonight)
    var isRead = false
    someone.host.changed = { isRead = true }
    someone.iPhone.set { $0.isFull = true }
    someone.iPhone.setPace(.atOnce)
    await someone.host.settled()
    for _ in 0..<200 where !isRead { try? await Task.sleep(for: .milliseconds(5)) }
    #expect(isRead)
    let now = someone.host.snapshot()
    let refused = now.facts.value(FactKey<LockAnswer.Refusal>("lock.refused"), at: now.now)
    #expect(refused != nil)
    #expect(now.usual == before)
    #expect(someone.pageID == .tonight)
  }
}
