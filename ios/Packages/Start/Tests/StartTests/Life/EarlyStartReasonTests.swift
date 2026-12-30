import Foundation
import Promises
import StageRules
import Testing

@testable import Start

// Timed: it waits in real seconds for work that ends by itself.

/// An early start in the calendar is offered with its reason.
@MainActor @Suite(.serialized) struct EarlyStartReasonTests {
  /// Each look the pages were drawn from: tomorrow's first start in it, and Home.
  private final class Seen {
    var looks: [(start: TimeOfDay?, home: String)] = []
  }

  private static let reason = "something at 8:00 am"

  /// Set up, with the calendar shared, closed, and an 8:00 am event tomorrow put in it.
  private func closed(_ calendar: PretendDay) async -> Someone {
    let before = Someone(hour: 20)
    before.hasDoors = true
    before.calendarPhone = calendar
    before.quiet = .seconds(60)
    // Set up as anyone is, waking at 7:30.
    await before.launch()
    for input in Someone.wholeSetup {
      if case .choose("keeps", let what) = input, what != "losesTrack" { continue }
      if case .tap("use") = input { await before.act(.step("awake", 6)) }
      await before.act(input)
    }
    for id in ["skip", "done", "not-now", "no-thanks"] where before.pageID != .tonight {
      await before.tap(id)
    }
    before.open(PageID("health-check"))
    await before.tap("none")
    await before.host.settled()
    // An alarm, which the offer's sentence says will ring.
    _ = await before.host.carryOut(.send(.plan(.add(.alarm))))
    await before.host.settled()
    before.now += 24 * 3600
    let today = before.iPhone.calendar.startOfDay(for: before.now)
    calendar.all = [
      DateInterval(start: today.addingTimeInterval((24 + 8) * 3600), duration: 3600)
    ]
    await before.front()
    await before.host.settled()
    let after = Someone(hour: 20, on: before.iPhone.asItIs())
    after.now = before.now
    after.hasDoors = true
    after.calendarPhone = calendar
    return after
  }

  private func shared() -> PretendDay {
    let calendar = PretendDay()
    calendar.allowed = true
    return calendar
  }

  private func drawing(_ someone: Someone) -> Seen {
    let seen = Seen()
    someone.quiet = .milliseconds(600)
    someone.draws = { host in
      host.changed = { [weak host] in
        Task { @MainActor in
          guard let host, host.isKnown else { return }
          let now = host.snapshotForPage()
          let start = now.facts.value(FactKey<TimeOfDay>("tomorrow.firstStart"), at: now.now)
          let home = Journey(Someone.features, at: .tonight, now)?.page(now)
          seen.looks.append((start, "\(String(describing: home))"))
        }
      }
    }
    return seen
  }

  @Test func theOfferNamesTheTimeFromTheFirstLook() async {
    let someone = await closed(shared())
    let seen = drawing(someone)
    await someone.launch()
    await someone.host.settled()
    await Someone.until { !seen.looks.isEmpty }
    #expect(seen.looks.first?.start == TimeOfDay(8))
    let shown = someone.host.snapshot()
    let offer = shown.facts.value(FactKey<Message>("home.question"), at: shown.now)
    #expect(offer?.detail?.text.contains(Self.reason) == true)

    // Agreed to, "Why" gives the time as the reason for the earlier wake-up.
    guard let offer = someone.host.snapshot().offer else {
      Issue.record("No offer")
      return
    }
    _ = await someone.host.carryOut(.send(.plan(.answer(offer.id, yes: true))))
    let now = someone.host.snapshot()
    let why = Journey(Someone.features, at: .tonightWhy, now)?.page(now)
    #expect("\(String(describing: why))".contains("You have something at 8:00\u{a0}am"))
  }

  @Test func aLateCalendarDrawsNothingAgain() async {
    let calendar = shared()
    let someone = await closed(calendar)
    let seen = drawing(someone)
    calendar.holdsAhead = true
    await someone.launch()
    await someone.host.settled()
    await Someone.until { !seen.looks.isEmpty }
    try? await Task.sleep(for: .milliseconds(100))
    #expect(seen.looks.first != nil && seen.looks.first?.start == nil)
    let drawn = seen.looks.count
    calendar.holdsAhead = false
    try? await Task.sleep(for: .milliseconds(300))
    #expect(seen.looks.count == drawn, "Drawn again under their finger")
  }
}
