import Foundation
import Promises
import StageRules
import Testing

@testable import Start

// Timed: it waits in real seconds for work that ends by itself.

/// A change offered in the real app, answered by the taps someone would make from Home.
@MainActor @Suite(.serialized) struct OfferAnswerTests {
  enum Offered: CaseIterable {
    case earlyStart, lateEvent, clocks
  }

  /// Set up, at 8:00 pm, on an evening with this to offer.
  private func someone(_ offered: Offered) async -> Someone {
    let calendar = PretendDay()
    calendar.allowed = true
    let before = Someone(hour: 20)
    before.hasDoors = true
    before.calendarPhone = calendar
    before.quiet = .seconds(60)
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
    _ = await before.host.carryOut(.send(.plan(.add(.alarm))))
    await before.host.settled()
    // 4 March. The clocks in Toronto go forward on the 8th, and the steps towards it have begun.
    before.now += 24 * 3600
    let today = before.iPhone.calendar.startOfDay(for: before.now)
    switch offered {
    case .earlyStart:
      calendar.all = [hour(24 + 8, after: today)]
    case .lateEvent:
      calendar.all = [hour(22.5, after: today)]
    case .clocks: break
    }
    await before.front()
    await before.host.settled()
    let after = Someone(hour: 20, on: before.iPhone.asItIs())
    after.now = before.now
    after.hasDoors = true
    after.calendarPhone = calendar
    after.quiet = .milliseconds(600)
    var looks = 0
    after.draws = { host in
      host.changed = { [weak host] in
        Task { @MainActor in
          guard let host, host.isKnown else { return }
          _ = host.snapshotForPage()
          looks += 1
        }
      }
    }
    await after.launch()
    await after.host.settled()
    await Someone.until { looks > 0 }
    // The messages are among what's started last.
    await Someone.until { after.host.started.messages != nil }
    after.open(.tonight)
    return after
  }

  private func hour(_ hours: Double, after day: Date) -> DateInterval {
    DateInterval(start: day.addingTimeInterval(hours * 3600), duration: 3600)
  }

  private func line(_ someone: Someone) -> Message? {
    let now = someone.host.snapshot()
    return now.facts.value(FactKey<Message>("home.question"), at: now.now)
  }

  private func isOffer(_ message: Message?) -> Bool { message?.id.hasPrefix("offer-") == true }

  /// Home's line, then the page it opens.
  private func asked(_ someone: Someone, _ offered: Offered) async -> Bool {
    guard isOffer(line(someone)) else {
      Issue.record("\(offered): no offer on Home, but \(String(describing: line(someone)?.id))")
      return false
    }
    await someone.tap("question")
    #expect(someone.pageID == PageID("offer"), "\(offered)")
    #expect(someone.page?.main?.id == "accept", "\(offered): \(String(describing: someone.page))")
    return true
  }

  /// As a page writes it.
  private func written(_ time: Date, _ someone: Someone) -> String {
    let at = someone.iPhone.calendar.dateComponents([.hour, .minute], from: time)
    let hour = (at.hour ?? 0) % 12
    if at.hour == 0, at.minute == 0 { return "midnight" }
    let minute = String(format: "%02d", at.minute ?? 0)
    return "\(hour == 0 ? 12 : hour):\(minute)\u{a0}\((at.hour ?? 0) < 12 ? "am" : "pm")"
  }

  @Test(arguments: Offered.allCases) func aYesMovesTheLockTonight(_ offered: Offered) async {
    let someone = await someone(offered)
    let was = someone.status.span
    let usual = someone.host.snapshot().usual
    guard await asked(someone, offered) else { return }
    let answered = someone.host.snapshot().offer?.id
    await someone.tap("accept")
    await someone.host.settled()
    #expect(someone.status.span != was, "\(offered): \(String(describing: was))")
    #expect(someone.host.snapshot().usual == usual, "\(offered): for tonight only")
    #expect(someone.pageID == .tonight)
    // Home gives the time that's now true.
    if let lock = someone.status.span?.lock {
      let home = String(describing: someone.page)
      #expect(home.contains(written(lock, someone)), "\(offered): \(home)")
    }
    #expect(!isOffer(line(someone)), "\(offered)")
    // Another change may be waiting by now. This one is over.
    #expect(someone.host.snapshot().offer?.id != answered, "\(offered)")
  }

  @Test(arguments: Offered.allCases) func aNoChangesNothingAndIsHeard(_ offered: Offered) async {
    let someone = await someone(offered)
    let was = someone.status.span
    guard await asked(someone, offered) else { return }
    await someone.tap("keep")
    await someone.host.settled()
    #expect(someone.status.span == was, "\(offered)")
    #expect(!isOffer(line(someone)), "\(offered)")
    someone.now += 600
    await someone.front()
    await someone.host.settled()
    #expect(!isOffer(line(someone)), "\(offered): asked again")
  }

  /// The page is still up when apps lock.
  @Test(arguments: Offered.allCases) func aLateYesLeavesTheLockAlone(_ offered: Offered) async {
    let someone = await someone(offered)
    guard await asked(someone, offered), let lock = someone.status.span?.lock else { return }
    someone.wait(until: lock.addingTimeInterval(60))
    await someone.front()
    await someone.host.settled()
    let locked = someone.status
    #expect(locked.isNight, "\(offered): \(locked.state)")
    await someone.tap("accept")
    await someone.host.settled()
    #expect(someone.status.span == locked.span, "\(offered)")
    #expect(!isOffer(line(someone)), "\(offered)")
  }
}
