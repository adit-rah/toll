import Foundation
import Pages
import Promises
import StandIns

@testable import StageRules

func word(_ text: String) -> Phrase { Phrase(text) }

/// The person in the pictures, at a time on the pictures' night.
func moment(_ hour: Int, _ minute: Int = 0, state: LockState? = nil) -> Snapshot {
  .standIn(at: TimeOfDay(hour, minute), state: state)
}

let nightState = LockState.locked(Locked(since: Date(timeIntervalSince1970: 0)))

func page(
  _ layout: Page.Layout, id: String = "p", wayOut: Page.WayOut? = nil, parts: [Part] = [],
  main: PageButton? = nil, others: [PageButton] = [], tab: Page.Tab? = nil,
  light: Page.Light = .usual
) -> Page {
  Page(
    PageID(id), layout, wayOut: wayOut, parts: parts, main: main, others: others, tab: tab,
    light: light)
}

func choices(_ names: [String], chosen: Set<String> = [], many: Bool = false) -> Part {
  .choices(id: "q", names.map { Choice($0, word($0)) }, chosen: chosen, many: many)
}

let lockButton = PageButton("lock", word("Lock apps now"), .main)

extension Block {
  /// Of the page's own buttons in it.
  var ids: [String] {
    if case .part(let part) = self { part.buttons.map(\.id) } else { [] }
  }
}
