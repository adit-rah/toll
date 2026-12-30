import Foundation
import Pages
import Promises
import Testing

@testable import SundayPages

/// While the app is told to be quiet, nothing here asks or offers anything about sleep.
@Suite struct QuietTests {
  static let quiet: [Situation] = [
    .newBaby, .hardTime, .ill, .away, .ramadan, .justTheLock,
  ]

  private func drawn(_ id: PageID, _ situation: Situation) async -> (Page, Snapshot) {
    let phone = await Phone()
    phone.wrote(-40..<14)
    await phone.reviewed(7)
    phone.at(14, 12)
    var now = phone.snapshot
    now.situation = situation
    func tell<V>(_ key: FactKey<V>, _ value: V) {
      now.facts[key] = Fact(value, source: .told, asOf: now.now)
    }
    tell(.asksAfternoons, true)
    tell(.twelveWeeks, TwelveWeeks(.longer, before: 400, after: 425))
    tell(.planAsks, [.awakeLonger, .unlockedOften, .sooner])
    tell(.lockMoved, LockMoved(minutes: 30, weeks: 2))
    tell(.illNights, [phone.night(-10)])
    tell(.recentWakeUps, (7..<14).map { WakeUp(phone.night($0), TimeOfDay(7)) })
    tell(.recentSleepStarts, (7..<14).map { SleepStart(phone.night($0), TimeOfDay(23, 40)) })
    tell(.freeMinutes, (0..<14).map { FreeMinutes(night: phone.night($0), minutes: 60) })
    return (Sunday.page(id, Sunday.State(), now), now)
  }

  @Test(arguments: quiet)
  func noPageAsksOrSaysAnythingAboutSleep(_ situation: Situation) async {
    let banned = [
      "asleep", "got up", "free time", "sleep longer", "can’t fall", "awake", "10-day",
      "were ill", "afternoons",
    ]
    for id in Sunday.pages {
      let (page, _) = await drawn(id, situation)
      let said = page.everything
      #expect(said.filter { $0.hasSuffix("?") && $0 != "What isn’t working?" } == [], "\(id)")
      for sentence in said {
        #expect(!banned.contains { sentence.contains($0) }, "\(id.rawValue): \(sentence)")
      }
    }
  }

  @Test func theLockIsStillSaid() async {
    let (week, now) = await drawn(.sunday, .newBaby)
    #expect(week.everything.contains("Your apps locked on 7 of 7 nights."))
    var state = Sunday.State()
    let steps = Sunday.tap(.tap("close"), on: .sunday, &state, now)
    #expect(steps.last == .close)
    let (month, _) = await drawn(.month, .newBaby)
    #expect(month.everything.contains { $0.hasPrefix("Your apps locked on ") })
  }
}
