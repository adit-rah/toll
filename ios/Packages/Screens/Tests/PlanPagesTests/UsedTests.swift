import Promises
import StandIns
import Testing

@testable import PlanPages

@Suite struct UsedTests {
  /// A card's page says what the card used, with the words a line's page has.
  @Test func aCardsPageSaysWhatItUsed() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    let sleep = YourPlan.page(PageID("used-sleep"), YourPlan.State(), phone.snapshot)
    #expect(sleep.title?.text == "What Dusk used")
    #expect(sleep.rowLines.contains { $0.contains("When you usually fall asleep") })
    let coffee = YourPlan.page(PageID("used-coffee"), YourPlan.State(), phone.snapshot)
    #expect(coffee.rowLines.contains { $0.contains("Coffee after lunch") })
    #expect(coffee.rowLines.contains { $0.contains("When you usually fall asleep") })
    #expect(sleep.main == nil && coffee.main == nil)
  }
}
