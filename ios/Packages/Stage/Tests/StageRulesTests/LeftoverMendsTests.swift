import Look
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
    #expect(held.isTap(at: 0.1))
    held.stepped(at: 0.5)
    #expect(!held.isTap(at: 0.55) && held.isTap(at: 0.8))
  }

  @Test func theFriendsTabSitsCloserSoFourWindowsFit() {
    #expect(BlockKind.gap(.list, .windows) == 8)
    #expect(Block.part(.friendWindows([])).kind == .windows)
    // About 20 points under the title, as far as four windows stay whole.
    #expect(Fit.closerUnderTitle(Page(.tonight, .list, tab: .friends)) == 2)
    #expect(Fit.closerUnderTitle(Page(.tonight, .list, tab: .sleep)) == 0)
  }
}

@Suite struct LeftoverRoomTests {
  /// Two groups of times and what each does have to stand clear of the button.
  @Test func aPageWithTwoGroupsUnderItsTitleGivesTheButtonRoom() {
    #expect(BlockKind.gap(.title, .heading) == 28 && BlockKind.gap(.note, .heading) == 32)
  }

  /// The steps belong together, closer to each other than to the sentence above them.
  @Test func theFirstStepStandsFurtherOffThanTheStepsDo() {
    let steps = Block.part(.steps([])).kind
    #expect(BlockKind.gap(.text, steps) > Metrics.Gap.aThingAndItsWords)
  }
}
