import Testing

@testable import Start

/// The list of apps comes up by itself once iPhone's question has gone, and never before.
@Suite struct SheetTurnTests {
  /// What was said at each look, up to the first that isn't "wait".
  private func look(_ free: [Bool]) -> [SheetTurn.Say] {
    var (turn, said) = (SheetTurn(), [SheetTurn.Say]())
    for isFree in free {
      said.append(turn.looked(isFree: isFree))
      if said.last != .wait { break }
    }
    return said
  }

  @Test func onAFreeScreenItComesAtOnce() {
    #expect(look([true, true]) == [.wait, .show])
  }

  /// In front for a moment, gone again as Face ID leaves, and then really free.
  @Test func aQuestionLeavingInTwoMovementsIsWaitedOut() {
    let screen = [false, false, true, true, false] + Array(repeating: true, count: 6)
    let said = look(screen)
    #expect(said.count == screen.count && said.last == .show)
    #expect(said.dropLast().allSatisfy { $0 == .wait })
  }

  /// It was shown all the same, over whatever was there, and nobody saw it.
  @Test func overSomethingThatStaysItNeverComes() {
    let said = look(Array(repeating: false, count: 1000))
    #expect(said.last == .giveUp && !said.contains(.show) && said.count == SheetTurn.most)
  }
}
