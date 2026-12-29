import Testing

@testable import Messages

@Suite struct CardPageTests {
  @Test func aCardThatClaimsSomethingOpensWhatItUsed() {
    let pages = [
      "coffee-card": "why-lastCoffee", "go-outside-card": "why-goOutside",
      "dim-lights-card": "why-dimLights", "ran-later": "used-sleep", "nap-before": "used-sleep",
      "try-no-coffee": "used-coffee",
    ]
    for (card, page) in pages {
      #expect(Recipe.cards.first { $0.id == card }?.opens.rawValue == page, "\(card)")
    }
  }
}
