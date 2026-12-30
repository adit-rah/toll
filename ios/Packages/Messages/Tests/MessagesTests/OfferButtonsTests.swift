import Testing

@testable import Messages

/// An offer can move other nights' times, which only its page has room to say. So no notification
/// carries one: it's a question in the app, where a tap opens the page.
@Suite struct OfferButtonsTests {
  @Test func anOfferIsNeverANotification() {
    let offers = Recipe.all.filter { $0.id.hasPrefix("offer-") }
    #expect(offers.count >= 8)
    for offer in offers {
      #expect(offer.surfaces == [.question], "\(offer.id)")
      #expect(offer.opens.rawValue == "offer", "\(offer.id)")
    }
  }
}
