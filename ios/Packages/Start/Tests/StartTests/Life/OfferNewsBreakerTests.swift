import Foundation
import Promises
import StageRules
import Testing

@testable import Start

/// "That didn't go through" is only said of what didn't.
@MainActor @Suite(.serialized) struct OfferNewsBreakerTests {
  private let news = "That didn’t go through."

  private func mornings() async -> OfferLife {
    let life = OfferLife { day, weekday in
      (23.5 * 60 + Double(day % 5) * 3, (day >= 0 && weekday >= 6 ? 33.25 : 31.5) * 60)
    }
    await life.setUp()
    _ = await life.someone.host.carryOut(.send(.plan(.add(.alarm))))
    _ = await life.someone.host.carryOut(
      .send(.plan(.setLine(.alarm, TimeOfDay(6, 45), ends: nil))))
    #expect(await life.live(until: "steadyMornings"))
    return life
  }

  /// The question went while the page was open. What they chose is theirs, and it's set.
  @Test(arguments: ["same", "hour", "none"]) func anAlarmThatIsSetIsntSaidToHaveFailed(
    _ choice: String
  ) async {
    let life = await mornings()
    let someone = life.someone
    someone.open(PageID("alarm-time"))
    guard let ends = life.offer?.ends else { return }
    let was = someone.host.snapshot().plan?.line(.alarm)?.time
    someone.wait(until: ends.addingTimeInterval(5 * 3600))
    await someone.act(.choose("wake", choice))
    await someone.host.settled()
    let alarm = someone.host.snapshot().plan?.line(.alarm)?.time
    #expect(alarm != was)
    #expect(
      !life.words.contains(news), "\(choice), now \(String(describing: alarm)): \(life.words)")
  }

  /// The first yes was to a question that had gone. The second is taken, and nothing says otherwise.
  @Test func aYesThatIsTakenEndsTheNews() async {
    let life = await OfferLife.evening([22.5])
    let someone = life.someone
    await life.calendarChanges(to: [23.25])
    await someone.tap("accept")
    await someone.host.settled()
    #expect(life.words.contains(news))
    someone.open(PageID("offer"))
    let before = someone.status.span
    await someone.tap("accept")
    await someone.host.settled()
    #expect(someone.status.span != before)
    #expect(!life.words.contains(news), "\(someone.pageID.rawValue): \(life.words)")
  }

  /// They skip tonight themselves right after a skip that came too late.
  @Test func aSkipThatIsTakenEndsTheNews() async {
    let life = await OfferLife.evening([22.5])
    let someone = life.someone
    await life.calendarChanges(to: [23.25])
    await someone.tap("skip")
    await someone.host.settled()
    #expect(life.words.contains(news))
    someone.open(PageID("offer"))
    await someone.tap("skip")
    await someone.host.settled()
    if case .skipped = someone.status.state {} else { Issue.record("\(someone.status.state)") }
    #expect(!life.words.contains(news), "\(life.words)")
  }

  /// A yes or a skip that was taken says nothing of the kind.
  @Test(arguments: ["accept", "keep", "skip"]) func whatIsTakenSaysNothing(_ tap: String) async {
    let life = await OfferLife.evening([22.5])
    await life.someone.tap(tap)
    await life.someone.host.settled()
    #expect(!life.words.contains(news), "\(life.words)")
    #expect(!life.home.joined().contains(news))
  }

  /// The same button twice before the first has its answer: the page is still there to tap.
  @Test(arguments: ["accept", "keep", "skip"]) func tappedTwiceItWentThroughOnce(_ tap: String)
    async throws
  {
    let life = await OfferLife.evening([22.5])
    let host = try #require(life.someone.host)
    let drawn = host.snapshot()
    var journey = try #require(Journey(Someone.features, at: PageID("offer"), drawn))
    let first = journey.tap(.tap(tap), host.snapshot(), drawn: drawn)
    let second = journey.tap(.tap(tap), host.snapshot(), drawn: drawn)
    var between = Between()
    let heard = [first, second].filter { between.start(.tap(tap), $0, at: .now) != nil }
    let answers = heard.map { steps in
      Task {
        await Walk.carryOut(steps) {
          0
        } turn: { _ in
        } hear: { _ in
        } by: {
          await host.carryOut(together: $0)
        }
      }
    }
    for answer in answers { await answer.value }
    await host.settled()
    #expect(life.offer == nil)
    #expect(!life.home.joined().contains(news), "\(life.home)")
  }
}
