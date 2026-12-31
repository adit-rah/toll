import Pages
import Testing

@testable import StageRules

/// What stands under a list: a quiet block belongs close to it, the white button a step further.
@Suite struct ListGapTests {
  @Test func aQuietBlockStandsCloseUnderItsList() {
    #expect(BlockKind.gap(.list, .quietButton, on: .view) == .byButton)
    #expect(BlockKind.gap(.list, .button, on: .view) == .introduces)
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
