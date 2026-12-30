import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct LeftoverMendsTests {
  /// It stepped twice a second: an hour later took six.
  @Test func holdingGoesAtTheIPhonesOwnPace() {
    var (now, steps) = (0.0, [Double]())
    while now < 2 {
      now += HeldStep.wait(after: now)
      steps.append(now)
    }
    #expect(steps[0] == 0.5 && steps.count { $0 < 1.05 } == 6)
    #expect(steps.count { $0 >= 1.55 } > steps.count { $0 >= 1.05 && $0 < 1.55 })
  }

  @Test func theLiftAfterAHoldIsNoStepMore() {
    var held = HeldStep()
    func lift(_ sign: String, at seconds: Double) -> (isTap: Bool, isHeld: Bool) {
      (held.isTap(on: sign, at: seconds), held.isHeld)
    }
    #expect(lift("later", at: 0.1) == (true, false))
    held.stepped(on: "later", at: 0.5)
    // The number doesn't fade again until the next tap.
    #expect(lift("later", at: 0.55) == (false, true))
    #expect(lift("later", at: 0.8) == (true, false))
    held.stepped(on: "later", at: 1.5)
    // One step too many is taken back with the other sign, at once.
    #expect(lift("sooner", at: 1.55) == (true, false))
  }

  @Test func theFriendsTabSitsCloserSoFourWindowsFit() {
    #expect(BlockKind.gap(.list, .windows) == Metrics.Space.close)
    #expect(Block.part(.friendWindows([])).kind == .windows)
    // About 20 points under the title, as far as four windows stay whole.
    #expect(Fit.closerUnderTitle(Page(.tonight, .list, tab: .friends)) == 2)
    #expect(Fit.closerUnderTitle(Page(.tonight, .list, tab: .sleep)) == 0)
  }
}

@Suite struct LeftoverRoomTests {
  /// Two groups of times and what each does have to stand clear of the button.
  @Test func aPageWithTwoGroupsUnderItsTitleGivesTheButtonRoom() {
    #expect(BlockKind.gap(.title, .heading) >= Metrics.Gap.wordsToWhatTheyIntroduce)
    #expect(BlockKind.gap(.note, .heading) >= BlockKind.gap(.title, .heading))
  }

  /// The steps belong together, closer to each other than to the sentence above them.
  @Test func theFirstStepStandsFurtherOffThanTheStepsDo() {
    let steps = Block.part(.steps([])).kind
    #expect(BlockKind.gap(.text, steps) > Metrics.Gap.aThingAndItsWords)
  }
}
