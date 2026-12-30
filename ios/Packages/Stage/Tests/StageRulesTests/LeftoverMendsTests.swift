import Look
import Promises
import Testing

@testable import StageRules

@Suite struct LeftoverMendsTests {
  @Test func holdingGoesFasterTheLongerItIsHeld() {
    var held = HeldStep()
    var sizes: [Int] = []
    for tick in 0..<24 { sizes.append(held.next(at: Double(tick) * 0.1)) }
    #expect(sizes.prefix(6).allSatisfy { $0 == 1 })
    #expect(sizes[6] == 3 && sizes[23] == 6)
    // Let go, and it's one step again.
    #expect(held.next(at: 10) == 1)
  }

  @Test func theFriendsTabSitsCloserSoFourWindowsFit() {
    #expect(BlockKind.gap(.list, .windows) == 8)
    #expect(Block.part(.friendWindows([])).kind == .windows)
    // About 20 points under the title, as far as four windows stay whole.
    #expect(Fit.closerUnderTitle(Page(.tonight, .list, tab: .friends)) == 2)
    #expect(Fit.closerUnderTitle(Page(.tonight, .list, tab: .sleep)) == 0)
  }
}

@Suite struct HandoverTests {
  /// Your sleep had slid in, and Your plan is under another picture: the list mustn't slide off.
  @Test func thePageGoingHearsTheMovementOfThePageComing() {
    let slid = Leaving(Movement.push.motion(MoveSettings()), back: true)
    let turns = Leaving(Movement.tilt.motion(MoveSettings()), back: false)
    var handover = Handover<String>()
    #expect(handover.take(slid) == nil)
    #expect(handover.ask("plan", as: turns) == nil)
    #expect(handover.take(turns) == "plan")
    #expect(handover.take(turns) == nil)
    #expect(handover.ask("next", as: turns) == "next")
    #expect(handover.take(turns) == nil)
    // A choice that turns the page is drawn chosen first, though the page leaves the same way.
    let chosen = Leaving(turns.motion, back: false, turned: 1)
    #expect(handover.ask("answer", as: chosen) == nil)
    #expect(handover.take(chosen) == "answer")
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
