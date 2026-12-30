import Foundation
import Messages
import Promises
import StageRules
import Testing
import WidgetRules

@testable import Start

/// The app comes back with a page still open, and a yes to what that page shows is taken.
@MainActor @Suite(.serialized) struct OfferLeftOpenBreakerTests {
  private func accepts(_ life: OfferLife) -> Bool {
    life.someone.controls.contains(.tap("accept"))
  }

  /// A question left open overnight. The next evening's own question is opened from the widget.
  @Test(arguments: ["offer", "ask-coffee"]) func aYesFromTheWidgetIsTaken(_ left: String) async {
    let life = await OfferLife.evening(left == "offer" ? [22.5] : [])
    let someone = life.someone
    someone.open(PageID(left))
    await life.nextDay()
    await life.calendarChanges(to: [22.5])
    #expect(life.offer != nil)
    someone.go(to: PageID("offer"))
    #expect(accepts(life), "\(life.words)")
    let read = life.words
    let before = life.times(someone.status.span)
    await someone.tap("accept")
    await someone.host.settled()
    #expect(life.times(someone.status.span) != before, "\(read)")
  }

  /// The same, coming back to the page by opening the app.
  @Test func aYesOnThePageLeftOpenIsTaken() async {
    let life = await OfferLife.evening([22.5])
    let someone = life.someone
    #expect(accepts(life))
    await life.nextDay()
    await life.calendarChanges(to: [22.5])
    #expect(accepts(life), "\(life.words)")
    let before = life.times(someone.status.span)
    await someone.tap("accept")
    await someone.host.settled()
    #expect(life.times(someone.status.span) != before)
  }

  private func line(_ life: OfferLife) -> String {
    life.someone.open(.tonight)
    _ = life.someone.host.snapshot()
    let now = life.someone.host.snapshot()
    return now.facts.value(FactKey<Message>("home.question"), at: now.now)?.id ?? "nothing"
  }

  /// Where the first yes only closed the page, Home still asks, and a second one is taken.
  @Test func aSecondYesIsTaken() async {
    let life = OfferLife()
    await life.setUp()
    // Past setup's first days, which ask only what the plan needs.
    for _ in 0..<6 { await life.nextDay() }
    let someone = life.someone
    await life.calendarChanges(to: [22.5])
    someone.open(PageID("offer"))
    await life.nextDay()
    await life.calendarChanges(to: [22.5])
    let before = life.times(someone.status.span)
    await someone.tap("accept")
    await someone.host.settled()
    if life.times(someone.status.span) != before { return }
    #expect(line(life) == "offer-late-event")
    #expect(await life.answer(true))
    #expect(life.times(someone.status.span) != before)
  }

  private func secondSunday() async -> OfferLife {
    let life = OfferLife { day, _ in (23.5 * 60 + Double(day % 5) * 3, 30 * 60) }
    await life.setUp()
    #expect(await life.live(until: "earlier"))
    life.someone.open(PageID("sunday"))
    await life.someone.act(.choose("lock", "right"))
    await life.answer(true)
    for _ in 0..<7 { await life.nextDay() }
    return life
  }

  /// To the review's last page, by its own buttons.
  private func review(_ life: OfferLife, awake: String) async {
    let someone = life.someone
    someone.open(PageID("sunday"))
    for _ in 0..<8 where someone.pageID != PageID("sunday-next") {
      if someone.pageID == PageID("sunday-awake") {
        await someone.act(.choose("awake", awake))
      } else if someone.pageID == PageID("sunday-unlocks") {
        await someone.act(.choose("unlocks", "keep"))
      } else if let next = someone.page?.main?.id {
        await someone.tap(next)
      }
      await someone.host.settled()
    }
  }

  /// Answering the review's question can change what the plan offers on the next page.
  @Test(arguments: ["yes", "no"]) func theAnswerBeforeItDoesntSpoilTheYes(_ awake: String) async {
    let life = await secondSunday()
    let someone = life.someone
    let was = life.offer
    await review(life, awake: awake)
    #expect(someone.pageID == PageID("sunday-next"))
    let before = someone.host.snapshot().usual
    if someone.controls.contains(.tap("offer")) {
      await someone.tap("offer")
      await someone.tap("accept")
    } else if someone.controls.contains(.choose("change", "yes")) {
      await someone.act(.choose("change", "yes"))
    } else {
      return
    }
    await someone.host.settled()
    #expect(someone.host.snapshot().usual != before)
  }

  /// The review's last page, left open until the next week’s review.
  @Test func theReviewLeftOpenAWeekTakesTheYes() async {
    let life = await secondSunday()
    let someone = life.someone
    await review(life, awake: "no")
    let was = life.offer?.id
    for night in 1...7 {
      await life.nextDay()
      guard someone.controls.contains(.choose("change", "yes")) else { continue }
      guard life.offer?.id != was else { continue }
      let before = someone.host.snapshot().usual
      await someone.act(.choose("change", "yes"))
      await someone.host.settled()
      #expect(someone.host.snapshot().usual != before, "\(someone.clock)")
      return
    }
  }

  /// "Skip tonight" leaves this night open, and no other.
  @Test func skipTonightIsOnlyTonight() async {
    let life = await OfferLife.evening([22.5])
    let someone = life.someone
    #expect(someone.controls.contains(.tap("skip")), "\(life.words)")
    let usual = someone.host.snapshot().usual
    await someone.tap("skip")
    await someone.host.settled()
    if case .skipped = someone.status.state {} else { Issue.record("\(someone.status.state)") }
    #expect(life.offer == nil)
    #expect(!life.home.joined().contains("calendar"), "\(life.home)")
    someone.wait(minutes: 5 * 60)
    #expect(!someone.iPhone.isShut)
    await life.nextDay()
    #expect(someone.host.snapshot().usual == usual)
    life.night("the night after")
  }

  /// The event moved while the page was open, so "Skip tonight" was read for another question.
  @Test func skipTonightIsForTheEventOnThePage() async {
    let life = await OfferLife.evening([22.5])
    let someone = life.someone
    await life.calendarChanges(to: [23.25])
    await someone.tap("skip")
    await someone.host.settled()
    if case .skipped = someone.status.state { Issue.record("skipped") }
    #expect(life.offer != nil)
    someone.open(PageID("offer"))
    await someone.tap("skip")
    await someone.host.settled()
    if case .skipped = someone.status.state {} else { Issue.record("\(someone.status.state)") }
  }

  @Test func anEarlyStartHasNoSkip() async {
    let life = await OfferLife.evening([31.5])
    #expect(accepts(life))
    #expect(!life.someone.controls.contains(.tap("skip")))
  }
}
