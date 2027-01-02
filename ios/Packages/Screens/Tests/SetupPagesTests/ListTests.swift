import Foundation
import Promises
import Testing

@testable import SetupPages

/// "Choose apps": iPhone's question about Screen Time, and then its list, which opens by itself. Once it
/// came up before anyone had tapped.
@Suite struct ListTests {
  private func atTheApps() async -> Phone {
    let phone = await Phone()
    phone.sleeps(.init(23, 40), .init(7))
    phone.page = .whichApps
    phone.waitsFor = [.screenTime, .chooseApps]
    return phone
  }

  @Test func theListWaitsForTheAnswerHoweverLateItComes() async {
    let phone = await atTheApps()
    await phone.tap("choose")
    #expect(phone.asked == [.screenTime])
    phone.go(6, 20)
    #expect(phone.asked == [.screenTime] && phone.page == .whichApps)
    await phone.answer(.screenTime, true)
    #expect(phone.asked == [.screenTime, .chooseApps] && phone.page == .whichApps)
    await phone.answer(.chooseApps, true)
    #expect(phone.page == .offers)
  }

  /// Allowed in Settings, or heard again: without a tap the list stays away.
  @Test func aYesNobodyTappedForOpensNothing() async {
    let phone = await atTheApps()
    await phone.answer(.screenTime, true)
    #expect(phone.asked.isEmpty && phone.page == .whichApps)
    await phone.tap("choose")
    #expect(phone.asked == [.chooseApps])
  }

  @Test func anAnswerHeardTwiceOpensItOnce() async {
    let phone = await atTheApps()
    await phone.tap("choose")
    await phone.answer(.screenTime, true)
    await phone.answer(.screenTime, true)
    #expect(phone.asked == [.screenTime, .chooseApps])
  }

  /// Nothing came back. The button is still there, and the page can be left.
  @Test func anAnswerThatNeverComesLeavesThePageAsItWas() async {
    let phone = await atTheApps()
    let before = phone.drawn
    await phone.tap("choose")
    #expect(phone.drawn == before && phone.drawn.wayOut == .back)
    phone.reopen()
    await phone.answer(.screenTime, true)
    #expect(phone.asked == [.screenTime])
  }

  /// It couldn't open, or was closed: the page stands there, and one more tap does it.
  @Test func aListThatCameToNothingIsOneTapAway() async {
    let phone = await atTheApps()
    await phone.tap("choose")
    await phone.answer(.screenTime, true)
    await phone.answer(.chooseApps, false)
    #expect(phone.page == .whichApps && phone.drawn.main?.label.text == "Choose apps")
    #expect(phone.drawn.others.map(\.id) == ["no-lock"])
    await phone.tap("choose")
    #expect(phone.asked.last == .chooseApps && phone.asked.count == 3)
    await phone.answer(.chooseApps, true)
    #expect(phone.page == .offers)
  }

  @Test func aNoHasItsOwnPageAndLaterYesWaitsForATap() async {
    let phone = await atTheApps()
    await phone.tap("choose")
    await phone.answer(.screenTime, false)
    #expect(phone.page == .noAccess)
    await phone.tap("choose")
    await phone.answer(.screenTime, true)
    #expect(phone.page == .whichApps && !phone.asked.contains(.chooseApps))
  }

  /// Someone who comes back to the page finds what they chose, and needn't choose it again.
  @Test func comingBackKeepsTheirApps() async {
    let phone = await atTheApps()
    await phone.answer(.screenTime, true)
    await phone.answer(.chooseApps, true)
    phone.page = .whichApps
    #expect(phone.drawn.main?.label.text == "Keep the 6 you chose")
    await phone.tap("keep-apps")
    #expect(phone.page == .offers)
  }
}
