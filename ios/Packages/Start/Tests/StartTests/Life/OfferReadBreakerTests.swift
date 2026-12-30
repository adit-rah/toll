import Foundation
import Promises
import Testing

// Timed: it waits in real seconds for work that ends by itself.

/// What someone answers is what they read. A page is drawn again up to 20 seconds after time has
/// changed what it says, and the tap goes by how things stand at the tap.
@MainActor @Suite(.serialized) struct OfferReadBreakerTests {
  @Test func aYesToALaterLockNeverLocksEarlier() async {
    let life = await OfferLife.evening([22.5], month: 3, day: 3)
    let someone = life.someone
    #expect(life.words.contains("Lock at midnight tonight?"))
    let was = someone.status.span
    // The event is taken out of the calendar, and the page hasn't been drawn since.
    await life.calendarChanges(to: [])
    await someone.tap("accept")
    await someone.host.settled()
    #expect(someone.status.span == was)
  }

  @Test func aYesForTonightNeverChangesEveryNight() async {
    let life = OfferLife { _, _ in (23.5 * 60, 30 * 60) }
    await life.setUp()
    guard await life.live(until: "earlier") else {
      Issue.record("no change waits behind it")
      return
    }
    await life.calendarChanges(to: [30])
    let someone = life.someone
    someone.open(PageID("offer"))
    #expect(life.words.contains("Yes, for tonight"), "\(life.words)")
    guard let ends = life.offer?.ends else { return }
    // The question ends at the earlier lock it asked about, with its page still up.
    someone.wait(until: ends.addingTimeInterval(10))
    let hours = someone.host.snapshot().usual
    await someone.tap("accept")
    await someone.host.settled()
    #expect(someone.host.snapshot().usual == hours)
  }

  /// Home says nothing more about an early start that has been answered.
  @Test(arguments: [true, false]) func homeIsDoneWithAnAnsweredEarlyStart(_ yes: Bool) async {
    let life = await OfferLife.evening([31.5])
    await life.answer(yes)
    #expect(!life.home.joined(separator: "|").contains("earlier tomorrow"), "\(life.home)")
  }

  /// Fridays lock at another time than the rest of the week.
  @Test func theNoToALateEventNamesTonightsLock() async {
    let life = await OfferLife.evening([23], month: 4, day: 9) { _, weekday in
      weekday >= 6 ? (24.25 * 60, 32.5 * 60) : (23.5 * 60, 31.5 * 60)
    }
    guard let lock = life.times(life.someone.status.span).first else { return }
    let keep = life.someone.page?.others.first?.label.text.replacingOccurrences(
      of: "\u{a0}", with: " ")
    #expect(keep == "Keep \(OfferLife.written(lock))", "\(life.words)")
  }
}
