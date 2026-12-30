import Pages
import Promises

/// Windows are all that's sold, and nothing sold says lock, unlock or block: not the page that sells
/// them or names one for sale, not a message that does, and not the words for large text.

/// The windows with a price, and the names no other thing has.
private let forSale: Set<String> = ["lake", "rain", "train", "snow", "wing", "orbit"]

private let namesOnSale = [
  "mountain lake", "night train", "first snow", "night flight", "every window", "give a window",
]

// Every sentence of every page walked comes through here, and a regex written in a function is built
// again each time: that alone made the screens' tests three times as long. So one is only built for a
// sentence that has the letters it looks for.
private func namesSomethingForSale(_ text: String) -> Bool {
  let text = text.lowercased()
  if namesOnSale.contains(where: { text.contains($0) }) { return true }
  guard ["$", "€", "£", "¥", "buy", "for sale"].contains(where: { text.contains($0) }) else {
    return false
  }
  return text.contains(/[$€£¥]\s?\d|\b(?:buy|buys|for sale)\b/)
}

private func saysIt(_ text: String) -> Bool {
  let text = text.lowercased()
  return text.contains("lock")
    && text.contains(/\b(?:un)?lock(?:s|ed|ing)?\b|\bblock(?:s|ed|ing|er)?\b/)
}

private func offersAWindow(_ page: Page) -> Bool {
  page.parts.contains {
    guard case .windows(_, let choices, _, _) = $0 else { return false }
    return choices.contains { forSale.contains($0.id.rawValue) }
  }
}

/// A padlock drawn says it too.
private func drawsAPadlock(_ part: Part) -> Bool {
  switch part {
  case .card(let card): card.locked
  case .bigTime(_, _, _, let locked, _): locked
  case .rows(let rows), .group(_, let rows): rows.contains(where: \.locked)
  default: false
  }
}

/// The words that shouldn't be on a page that sells.
func soldWords(_ page: Page) -> [String] {
  let said = phrases(page)
  guard offersAWindow(page) || said.contains(where: namesSomethingForSale) else { return [] }
  return said.filter(saysIt) + (page.parts.contains(where: drawsAPadlock) ? ["a padlock"] : [])
}

func soldWords(_ message: Message) -> [String] {
  let said =
    ([message.title, message.detail].compactMap { $0 } + message.buttons.map(\.label))
    .flatMap { [$0.text, $0.spoken, $0.large].compactMap { $0 } }
  return said.contains(where: namesSomethingForSale) ? said.filter(saysIt) : []
}
