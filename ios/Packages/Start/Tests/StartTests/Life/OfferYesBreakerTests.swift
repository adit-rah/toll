import Foundation
import Promises
import Testing

// Timed: it waits in real seconds for work that ends by itself.

/// Every change that lasts, offered by the real plan after weeks of nights, then lived with.
@MainActor @Suite(.serialized) struct OfferYesBreakerTests {
  nonisolated static let kinds = [
    "earlier", "goBack", "lockLater", "asleepSoon", "lockSooner", "weekends", "oneWeekday",
    "steadyMornings",
  ]

  private func life(_ kind: String) -> OfferLife {
    let h = 60.0
    let varies: @Sendable (Int) -> Double = { d in Double((d % 5 + 5) % 5 - 2) * 3 }
    switch kind {
    case "earlier", "goBack": return OfferLife { d, _ in (23.5 * h + varies(d), 30 * h) }
    case "lockLater":
      return OfferLife { d, _ in
        ((d < 0 ? 23 : 24.5) * h + varies(d), (d < 0 ? 32.5 : 32.25) * h)
      }
    case "asleepSoon":
      return OfferLife { d, _ in
        ((d < 0 ? 23.5 : 23.1) * h + varies(d), (d < 0 ? 31.5 : 31) * h)
      }
    case "lockSooner":
      return OfferLife { d, _ in ((d < 0 ? 23.5 : 24) * h + varies(d), 31.8 * h) }
    case "weekends":
      return OfferLife { d, w in
        d >= 0 && w >= 6 ? (25 * h, 33 * h) : (23.5 * h + varies(d), 31.5 * h)
      }
    case "oneWeekday":
      return OfferLife { d, w in ((d >= 0 && w == 4 ? 24 : 23.5) * h, 30.75 * h) }
    case "ownWeekends":
      return OfferLife { d, w in w >= 6 ? (24.5 * h, 31 * h) : (23.5 * h + varies(d), 30 * h) }
    default:
      return OfferLife { d, w in
        (23.5 * h + varies(d), (d >= 0 && w >= 6 ? 33.25 : 31.5) * h)
      }
    }
  }

  private func offered(_ kind: String) async -> OfferLife? {
    let life = life(kind)
    await life.setUp()
    let named = ["asleepSoon": "lockLater", "ownWeekends": "earlier"][kind] ?? kind
    guard await life.live(until: named, days: 62, other: kind == "goBack") else {
      Issue.record("\(kind) was never offered")
      return nil
    }
    life.someone.open(PageID("offer"))
    return life
  }

  @Test(arguments: kinds) func theNewTimesHoldEveryNightAfter(_ kind: String) async {
    guard let life = await offered(kind) else { return }
    let someone = life.someone
    let before = someone.host.snapshot().usual
    let words = life.words
    await life.answer(true)
    guard let hours = someone.host.snapshot().usual?.byWeekday else { return }
    #expect(someone.host.snapshot().usual != before, "\(kind)")
    let isOnThePage = hours.contains { day, held in
      let was = before?.byWeekday[day]
      return (held.lock != was?.lock && words.contains(OfferLife.written(held.lock)))
        || (held.unlock != was?.unlock && words.contains(OfferLife.written(held.unlock)))
    }
    #expect(isOnThePage, "\(kind): \(words)")
    for _ in 0..<9 {
      let weekday = life.calendar.component(.weekday, from: someone.now)
      let held = hours[weekday]
      #expect(life.times(someone.status.span) == [held?.lock, held?.unlock], "\(kind)")
      if let span = someone.status.span {
        let minutes = Int(span.unlock.timeIntervalSince(span.lock) / 60)
        #expect(minutes >= life.sleeps, "\(kind) on \(weekday)")
      }
      life.night(kind)
      await life.nextDay()
      // One at a time: whatever comes next is refused, and changes nothing.
      if life.offer != nil { await life.answer(false) }
      #expect(someone.host.snapshot().usual?.byWeekday == hours, "\(kind)")
    }
  }

  /// A page that moves when apps lock or open says every time that it moves.
  @Test(arguments: kinds + ["ownWeekends"]) func thePageSaysEveryTimeItMoves(_ kind: String)
    async
  {
    guard let life = await offered(kind) else { return }
    let before = life.someone.host.snapshot().usual?.byWeekday ?? [:]
    let words = life.words
    await life.answer(true)
    for (day, held) in (life.someone.host.snapshot().usual?.byWeekday ?? [:]).sorted(by: {
      $0.key < $1.key
    }) {
      if held.lock != before[day]?.lock {
        #expect(words.contains(OfferLife.written(held.lock)), "lock on \(day): \(words)")
      }
      if held.unlock != before[day]?.unlock {
        #expect(words.contains(OfferLife.written(held.unlock)), "unlock on \(day): \(words)")
      }
    }
  }

  @Test func aNoToALastingChangeIsNotAskedAgainForFourWeeks() async {
    guard let life = await offered("asleepSoon") else { return }
    let hours = life.someone.host.snapshot().usual
    await life.answer(false)
    for _ in 0..<27 {
      await life.nextDay()
      #expect(life.offer == nil, "day \(life.day): \(String(describing: life.offer?.change))")
    }
    #expect(life.someone.host.snapshot().usual == hours)
  }

  @Test func oneThatIsNeverAnsweredChangesNothing() async {
    guard let life = await offered("asleepSoon"), let offer = life.offer else { return }
    let hours = life.someone.host.snapshot().usual
    for _ in 0..<7 { await life.nextDay() }
    #expect(life.offer?.id != offer.id)
    #expect(life.someone.host.snapshot().usual == hours)
  }
}
