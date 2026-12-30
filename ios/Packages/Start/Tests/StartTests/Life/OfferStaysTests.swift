import Foundation
import Promises
import Testing

@testable import Start

// Timed: it waits in real seconds for work that ends by itself.

/// Looking at an offer isn't answering it, and every change offered says what it moves.
@MainActor @Suite(.serialized) struct OfferStaysTests {
  private func line(_ life: OfferLife) -> String {
    _ = life.home
    let now = life.someone.host.snapshot()
    return now.facts.value(FactKey<Message>("home.question"), at: now.now)?.id ?? "nothing"
  }

  private func openedAndClosed(_ life: OfferLife) async {
    life.someone.open(.tonight)
    await life.someone.tap("question")
    #expect(life.someone.pageID == PageID("offer"))
    // The X at the top.
    life.someone.back()
    await life.someone.host.settled()
  }

  @Test(arguments: [31.5, 22.5]) func oneForTonightStaysOnHomeUntilAnswered(_ event: Double) async {
    // Past setup's first days, which ask only what the plan needs.
    let life = OfferLife()
    await life.setUp()
    _ = await life.someone.host.carryOut(.send(.plan(.add(.alarm))))
    for _ in 0..<7 { await life.nextDay() }
    await life.calendarChanges(to: [event])
    let was = line(life)
    #expect(was.hasPrefix("offer-"), "\(was)")
    await openedAndClosed(life)
    #expect(line(life) == was)
    life.someone.wait(minutes: 20)
    await life.someone.front()
    await life.someone.host.settled()
    #expect(line(life) == was, "20 minutes on")
    await openedAndClosed(life)
    await life.someone.launch()
    await life.someone.host.settled()
    #expect(line(life) == was, "opened again")
  }

  @Test func oneThatLastsStaysOnHomeUntilAnswered() async {
    let life = OfferLife { day, _ in ((day < 0 ? 23 : 24.5) * 60, (day < 0 ? 32.5 : 32.25) * 60) }
    await life.setUp()
    _ = await life.someone.host.carryOut(.send(.plan(.add(.alarm))))
    guard await life.live(until: "lockLater") else {
      Issue.record("never offered")
      return
    }
    // One question a day: another may have had today's turn.
    for _ in 0..<6 where !line(life).hasPrefix("offer-") { await life.nextDay() }
    let was = line(life)
    #expect(was.hasPrefix("offer-"), "\(was)")
    await openedAndClosed(life)
    #expect(line(life) == was)
    life.someone.wait(minutes: 20)
    await life.someone.front()
    await life.someone.host.settled()
    #expect(line(life) == was, "20 minutes on")
    await life.someone.launch()
    await life.someone.host.settled()
    #expect(line(life) == was, "opened again")
  }

  /// The drawings give steadier mornings no line of its own: it comes with Sunday's review, and in
  /// week two "Your mornings" opens its page. So from Monday to Thursday Home holds no offer.
  @Test func steadierMorningsHasNoLineOnAWeekday() async {
    let life = OfferLife { day, weekday in
      (23.5 * 60 + Double(day % 5) * 3, (day >= 0 && weekday >= 6 ? 33.25 : 31.5) * 60)
    }
    await life.setUp()
    _ = await life.someone.host.carryOut(.send(.plan(.add(.alarm))))
    guard await life.live(until: "steadyMornings") else {
      Issue.record("never offered")
      return
    }
    for _ in 0..<4 {
      await life.nextDay()
      #expect(!line(life).hasPrefix("offer-"), "\(life.someone.clock)")
    }
    #expect(life.offer.map { OfferLife.name($0.change) } == "steadyMornings")
  }
}
