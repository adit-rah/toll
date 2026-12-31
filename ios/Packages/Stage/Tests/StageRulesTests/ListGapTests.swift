import Pages
import Testing

@testable import StageRules

/// What stands under a list: a quiet block belongs close to it, the white button a step further.
@Suite struct ListGapTests {
  @Test func aQuietBlockStandsCloseUnderItsList() {
    #expect(BlockKind.gap(.list, .quietButton, on: .view) == .byButton)
    #expect(BlockKind.gap(.list, .button, on: .view) == .introduces)
  }

  @Test func boxesToTickStandFurtherFromTheHeadingAndFromAButtonThatIsAboutThem() {
    let box = Choice("a", word("I can’t stop thinking"))
    let many = Block.part(.choices(id: "why", [box], chosen: [], many: true)).kind
    #expect(many == .ticks)
    #expect(Block.part(.rows([Row("walk", word("Go outside"), end: .tick(true))])).kind == .ticks)
    #expect(BlockKind.gap(.heading, .ticks, on: .list) == .byButton)
    #expect(BlockKind.gap(.heading, .list, on: .list) == .words)
    #expect(BlockKind.gap(.ticks, .quietButton, on: .view) == .introduces)
    // To everything else they're rows like any others.
    for other in BlockKind.allCases where other != .ticks {
      #expect(
        BlockKind.gap(other, .ticks, on: .view) == BlockKind.gap(other, .list, on: .view)
          || other == .heading)
    }
  }

  @Test func theLineOnWhenAppsLockStandsApartFromTheChartAndCloseToItsButton() {
    for over in [BlockKind.chart, .list, .other] {
      #expect(BlockKind.gap(over, .factLine, on: .view) == .introduces)
    }
    #expect(BlockKind.gap(.factLine, .quietButton, on: .view) == .words)
    #expect(BlockKind.gap(.chart, .note, on: .view) == .words)
  }

  @Test func everywhereElseAQuietBlockIsAButton() {
    for other in BlockKind.allCases where other != .list && other != .quietButton {
      for layout in [Page.Layout.home, .view, .list] {
        #expect(
          BlockKind.gap(other, .quietButton, on: layout)
            == BlockKind.gap(other, .button, on: layout))
        #expect(
          BlockKind.gap(.quietButton, other, on: layout)
            == BlockKind.gap(.button, other, on: layout))
      }
    }
  }
}
