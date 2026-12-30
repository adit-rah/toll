import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import BadNightPages

/// How sleepy they are by day is asked first, and "Most days" never goes on to good news.
@Suite struct AfterEightWeeksTests {
  private func choose(_ often: String, asked: Bool) -> [PageStep] {
    var now = Snapshot.standIn()
    now.facts[.planAsks] = Fact(asked ? [.keptEightWeeks] : [], source: .told, asOf: now.now)
    var state = BadNight.start(.sleepyByDay, now)
    return BadNight.tap(.choose("sleepy", often), on: .sleepyByDay, &state, now)
  }

  private let good = PageID("ask-kept")

  @Test(arguments: ["rarely", "some"]) func otherwiseItGoesOn(often: String) {
    #expect(choose(often, asked: true).last == .go(good))
    #expect(choose(often, asked: false).last == .close)
  }

  @Test func mostDaysLeadsToTheSignsAndNeverOn() {
    let steps = choose("most", asked: true)
    #expect(steps.last == .go(PageID("signs-when-sleepy")))
    #expect(!steps.contains(.go(good)))
    #expect(steps.first == .send(.answer(message: good.rawValue, .yes)))
  }
}
