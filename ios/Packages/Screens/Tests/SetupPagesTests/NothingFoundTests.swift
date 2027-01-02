import Promises
import Testing

@testable import SetupPages

/// A page that needs times, opened when there are none.
@Suite struct NothingFoundTests {
  static let pages: [PageID] = [.askTimes, .foundTimes, .firstPlan, .pastLock]

  @Test(arguments: pages)
  func itAsksAsTheFirstTime(_ page: PageID) async {
    let phone = await Phone()
    phone.page = page
    #expect(phone.drawn.title?.text == "When do you usually sleep?")
    #expect(phone.drawn.lead?.text.hasSuffix("It stays on your iPhone.") == true)
    #expect(phone.drawn.main?.id == "health" && phone.drawn.others.map(\.id) == ["type"])
    phone.sleeps(.init(23, 30), .init(7))
    phone.state.kept.answered = true
    await phone.tap("health")
    #expect(phone.asked == [.health] && phone.page == .foundTimes)
  }

  @Test(arguments: pages)
  func appleHealthIsAskedAboutOnce(_ page: PageID) async {
    let phone = await Phone()
    phone.allowed[.health] = false
    phone.page = page
    #expect(phone.drawn.main?.id == "type" && phone.drawn.others.isEmpty)
    #expect(phone.drawn.says.contains("Apple Health couldn’t fill this in. A rough time is fine."))
    await phone.tap("type")
    #expect(phone.page == .typeTimes)
  }

  @Test(arguments: pages, [true, false])
  func whoeverSetsTheLockIsNeverAskedAboutSleep(_ page: PageID, hasTrouble: Bool) async {
    let phone = await Phone()
    phone.state.hasTrouble = hasTrouble
    if !hasTrouble { phone.state.kept.keepsUp = [.scheduleChanges] }
    phone.page = page
    #expect(phone.drawn.says == ["When should apps lock?", "Continue"])
    await phone.tap("times")
    #expect(phone.page == (hasTrouble ? .lockTimes : .lockDays))
  }
}
