import Foundation
import Promises
import Testing

@testable import StageRules

/// Nothing here is ever finished unless a test says so: a host that never answers.
@Suite struct UnderwayTests {
  let start = Date(timeIntervalSince1970: 1_000)

  private func later(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

  @Test func urgentGetsThroughWithinASecond() {
    var underway = Underway()
    let first = underway.start(.tap("five-minutes"), at: start)
    let atOnce = underway.start(.tap("urgent"), at: later(0.5))
    let afterASecond = underway.start(.tap("urgent"), at: later(1))
    #expect(first != nil)
    #expect(atOnce == nil)
    #expect(afterASecond != nil)
  }

  @Test func theSameTapWaitsForItsOwnFirstOrFiveSeconds() throws {
    var underway = Underway()
    let firstToken = underway.start(.tap("lock"), at: start)
    let first = try #require(firstToken)
    let held = underway.start(.tap("lock"), at: later(4.9))
    let givenUp = underway.start(.tap("lock"), at: later(5))
    #expect(held == nil)
    let second = try #require(givenUp)
    underway.finish(first)
    let whileSecondRuns = underway.start(.tap("lock"), at: later(5.1))
    #expect(whileSecondRuns == nil)
    underway.finish(second)
    let free = underway.start(.tap("lock"), at: later(5.2))
    #expect(free != nil)
  }

  @Test func leavingThePageForgetsWhatWasRunningThere() throws {
    var underway = Underway()
    let oldToken = underway.start(.tap("ok"), at: start)
    let old = try #require(oldToken)
    underway.forget()
    let new = underway.start(.tap("ok"), at: later(0.1))
    #expect(new != nil)
    // The old one answering late takes nothing from the new one.
    underway.finish(old)
    let again = underway.start(.tap("ok"), at: later(0.2))
    #expect(again == nil)
  }

  @Test func typingIsNeverHeldAndAHeldStepperWaitsForItsOwn() {
    var underway = Underway()
    let step = underway.start(.step("s", 1), at: start)
    let same = underway.start(.step("s", 1), at: later(0.1))
    let typed = underway.start(.type("f", "a"), at: later(0.1))
    let tap = underway.start(.tap("save"), at: later(0.1))
    #expect(step != nil && typed != nil && tap != nil)
    #expect(same == nil)
  }
}
