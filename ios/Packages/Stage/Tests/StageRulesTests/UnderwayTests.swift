import Foundation
import Pages
import Promises
import Testing

@testable import StageRules

/// Nothing here is ever finished unless a test says so: a host that never answers.
@Suite struct UnderwayTests {
  let start = ContinuousClock.now

  private func later(_ seconds: Double) -> ContinuousClock.Instant {
    start.advanced(by: .seconds(seconds))
  }

  private let lock = [PageStep.send(.lock(.lockNow(from: .app)))]
  private let plan = [PageStep.send(.plan(.dontWait)), .back]

  /// A tap that isn't heard is a broken button, whatever else the app is doing.
  @Test func noTapWaitsForAnother() {
    var underway = Between()
    let first = underway.start(.tap("lock"), lock, at: start)
    let next = underway.start(.tap("save"), plan, at: later(0.01))
    let urgent = underway.start(.tap("urgent"), [.send(.lock(.unlock(.urgent)))], at: later(0.02))
    let choice = underway.start(.choose("pause", "week"), lock, at: later(0.03))
    #expect(first != nil && next != nil && urgent != nil && choice != nil)
  }

  @Test func aWayOutCanBeTappedAsOftenAsTheyLike() {
    var underway = Between()
    for steps in [
      [PageStep.send(.lock(.unlock(.urgent)))], [.send(.lock(.unlockForHelp)), .call("911")],
      [.send(.lock(.imUp))],
    ] {
      let first = underway.start(.tap("out"), steps, at: start)
      let second = underway.start(.tap("out"), steps, at: later(0.01))
      #expect(first != nil && second != nil)
    }
  }

  @Test func onlyWhatCostsSomethingIsHeldBack() {
    for steps: [PageStep] in [
      lock, [.send(.window(.buy(.every)))], [.send(.friends(.invite("Sam")))],
      [.send(.lock(.deleteEverything))], [.ask(.notifications)],
    ] {
      var underway = Between()
      let first = underway.start(.tap("one"), steps, at: start)
      let second = underway.start(.tap("one"), steps, at: later(0.1))
      #expect(first != nil && second == nil)
      #expect(underway.atWork == ["one"])
    }
    var underway = Between()
    let first = underway.start(.tap("save"), plan, at: start)
    let second = underway.start(.tap("save"), plan, at: later(0.1))
    #expect(first != nil && second != nil && underway.atWork == [])
  }

  /// What was tapped, and not only what it asks for: the last tap wins, however fast they come.
  @Test func aSwitchAChoiceANumberOrAPlaceIsNeverHeldBack() {
    for input: PageInput in [
      .toggle("a", true), .choose("q", "a"), .step("n", 1), .move("a", to: 1), .type("w", "a"),
    ] {
      var underway = Between()
      let first = underway.start(input, lock, at: start)
      let second = underway.start(input, lock, at: later(0.01))
      #expect(first != nil && second != nil && underway.atWork == [], "\(input)")
    }
  }

  @Test func whatAPageKeepsForItselfCanBeKeptTwice() throws {
    #expect(![PageStep.send(.own(try OwnCommand("settings", "copy")))].isOnce)
    #expect([PageStep.send(.own(try OwnCommand("app", "tryAgain")))].isOnce)
  }

  @Test func theSameTapWaitsForItsOwnFirstOrFiveSeconds() throws {
    var underway = Between()
    let firstToken = underway.start(.tap("lock"), lock, at: start)
    let first = try #require(firstToken)
    let held = underway.start(.tap("lock"), lock, at: later(4.9))
    let givenUp = underway.start(.tap("lock"), lock, at: later(5))
    #expect(held == nil)
    let second = try #require(givenUp)
    underway.answered(first)
    let whileSecondRuns = underway.start(.tap("lock"), lock, at: later(5.1))
    #expect(whileSecondRuns == nil)
    underway.answered(second)
    let free = underway.start(.tap("lock"), lock, at: later(5.2))
    #expect(free != nil)
  }

  @Test func leavingThePageForgetsWhatWasRunningThere() throws {
    var underway = Between()
    let oldToken = underway.start(.tap("ok"), lock, at: start)
    let old = try #require(oldToken)
    underway.forget()
    let new = underway.start(.tap("ok"), lock, at: later(0.1))
    #expect(new != nil)
    // The old one answering late takes nothing from the new one.
    underway.answered(old)
    let again = underway.start(.tap("ok"), lock, at: later(0.2))
    #expect(again == nil)
  }

  @Test func commandsThatFollowEachOtherGoTogether() {
    let steps =
      lock + [.send(.plan(.dontWait)), .ask(.notifications), .send(.plan(.undo)), .go(.tonight)]
    #expect(Walk.parts(of: steps) == [0..<2, 2..<3, 3..<4, 4..<5])
    #expect(Walk.parts(of: []) == [])
  }

  /// "See my locks" went back one page of the two, and a gift put away left its page behind.
  @Test func pagesThatFollowEachOtherAreOneTurn() {
    #expect(Walk.parts(of: lock + [.back, .back]) == [0..<1, 1..<3])
    #expect(Walk.parts(of: [.close, .go(.settings)]) == [0..<2])
    #expect(Walk.parts(of: [.fade, .back]) == [0..<1, 1..<2])
  }

  /// Carried out as the stage does it, by someone who counts the pages they turn.
  @MainActor private final class Walker {
    var turns = 0
    var did: [[PageStep]] = []
    var heard: [PageInput] = []
    var during: @MainActor (Walker) -> Void = { _ in }
    var isBehind = false

    func walk(_ steps: [PageStep]) async {
      isBehind = await Walk.carryOut(steps) {
        turns
      } turn: {
        did.append($0)
        turns += 1
      } hear: {
        heard.append($0)
      } by: {
        self.did.append($0)
        self.during(self)
        return [.answered(.notifications, true)]
      }
    }
  }

  /// Whoever went back before a switch was saved found a page that still said what it had said, for as
  /// long as they touched it.
  @MainActor @Test func whatIsDoneAfterAPageWasDrawnIsStillToBeShown() async {
    let save = PageStep.send(.plan(.undo))
    for (steps, leaves, isBehind) in [
      ([save], true, true), ([save, .back], true, true), ([.back, save], false, true),
      ([save, .back], false, false), ([.back], false, false),
    ] {
      let walker = Walker()
      if leaves { walker.during = { $0.turns += 1 } }
      await walker.walk(steps)
      #expect(walker.isBehind == isBehind, "\(steps)")
    }
  }

  @MainActor @Test func aLateStepOrAnswerPullsNobodyBack() async {
    let asks: [PageStep] = [.go(.tonight), .ask(.notifications), .back, .send(.plan(.undo))]
    let stays = Walker()
    await stays.walk(asks)
    #expect(stays.did == asks.map { [$0] } && stays.heard.count == 2)
    let leaves = Walker()
    leaves.during = { if $0.turns == 1 { $0.turns += 1 } }
    await leaves.walk(asks)
    // What was asked for is still done. Only the page stays where they've gone.
    #expect(leaves.did == [asks[0], asks[1], asks[3]].map { [$0] } && leaves.heard.isEmpty)
  }
}
