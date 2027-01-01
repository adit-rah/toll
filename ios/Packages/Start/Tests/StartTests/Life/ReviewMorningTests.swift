import Foundation
import Pages
import Promises
import Testing

@testable import Start

/// The Sunday morning that Tonight says the week's review is ready.
@MainActor @Suite(.serialized) struct ReviewMorningTests {
  private func asked(_ life: OfferLife) -> String? {
    let now = life.someone.host.snapshot()
    return now.facts.value(FactKey<Message>("home.question"), at: now.now)?.id
  }

  /// A quarter of an hour after waking on the first Sunday that has a review.
  private func sunday() async -> OfferLife {
    let life = OfferLife()
    await life.setUp()
    for _ in 0..<30 {
      await life.nextDay()
      guard life.calendar.component(.weekday, from: life.someone.now) == 7 else { continue }
      life.someone.wait(till: 7, 45)
      await life.someone.front()
      await life.someone.host.settled()
      life.someone.open(.tonight)
      if asked(life) == "review-line" { break }
    }
    return life
  }

  @Test func theLineGoesOnceItsOpenedAndTheButtonIsBack() async throws {
    let life = await sunday()
    let someone = life.someone
    try #require(asked(life) == "review-line")
    #expect(!someone.controls.contains(.tap("outside")))
    await someone.tap("question")
    #expect(someone.pageID == PageID("sunday"))
    await someone.host.settled()
    someone.open(.tonight)
    #expect(asked(life) == nil, "Nothing else is asked in its place")
    #expect(!someone.controls.contains(.tap("question")))
    #expect(someone.controls.contains(.tap("outside")))
  }

  @Test func beingOutsideIsSaidFromThePageOfItsLine() async throws {
    let life = await sunday()
    let someone = life.someone
    try #require(asked(life) == "review-line")
    await someone.tap("goOutside")
    await someone.tap("outside")
    await someone.host.settled()
    #expect(someone.pageID == .tonight)
    #expect(!someone.controls.contains(.tap("goOutside")))
    let now = someone.host.snapshot()
    #expect(now.facts.value(FactKey<Bool>("outside.today"), at: now.now) == true)
  }
}
