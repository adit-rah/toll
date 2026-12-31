import Pages
import Promises
import Testing

@testable import StageRules

@Suite("Where a thumb reaches")
struct ReachTests {
  @Test("A small button at the top is for a tab's own page, unless the page says it lower down too")
  func corners() {
    func with(_ tab: Page.Tab?, others: [PageButton] = []) -> Page {
      Page(
        PageID("p"), .list, wayOut: tab == nil ? .close : nil, title: word("t"),
        corner: lockButton, others: others, tab: tab)
    }
    #expect(Reach.onlyAtTheTop(with(.friends)) == [])
    #expect(Reach.onlyAtTheTop(with(nil)) == ["lock"])
    #expect(Reach.onlyAtTheTop(with(nil, others: [lockButton])) == [])
  }
}
