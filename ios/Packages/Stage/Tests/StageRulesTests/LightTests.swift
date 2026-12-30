import Foundation
import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct LightTests {
  @Test func theClockChoosesAPictureAndListsStayDark() {
    #expect(LightLevel.of(page(.home), moment(9)) == .day)
    #expect(LightLevel.of(page(.home), moment(18, 20)) == .evening)
    // Just before 7:00 am this person is still locked, and the lock wins over the clock.
    #expect(LightLevel.of(page(.above), moment(6, 59)) == .locked)
    #expect(LightLevel.of(page(.above), moment(16, 59)) == .day)
    #expect(LightLevel.of(page(.above), moment(7)) == .day)
    #expect(LightLevel.of(page(.whole), moment(17)) == .evening)
    #expect(LightLevel.of(page(.list), moment(12)) == .lists)
    #expect(LightLevel.of(page(.list), moment(22)) == .lists)
  }

  @Test(arguments: [Page.Layout.list, .above, .whole, .home])
  func afterTheLockEveryPageIsTheLockedOne(layout: Page.Layout) {
    let locked = moment(1, 30, state: nightState)
    #expect(LightLevel.of(page(layout), locked) == .locked)
    #expect(LightLevel.of(page(layout), locked).palette == .locked)
  }

  @Test func awakeAtNightAndPaperSayTheirOwn() {
    let locked = moment(1, 30, state: nightState)
    #expect(LightLevel.of(page(.whole, light: .awakeAtNight), locked) == .awake)
    #expect(LightLevel.of(page(.list, light: .paper), locked) == .paper)
    #expect(LightLevel.awake.palette.mainButton == nil)
    #expect(LightLevel.awake.isNight)
    #expect(!LightLevel.paper.isNight)
  }

  @Test func aFriendsPictureIsLitByTheirHour() {
    let look = WindowLook(window: .rooftops, shape: .plain, frame: .white)
    let theirs = Page(
      PageID("sam"), .whole,
      picture: .friend(FriendWindow(look: look, hour: .day, lightIsOn: true)))
    #expect(LightLevel.of(theirs, moment(23)) == .day)
  }

  /// A daytime lock alone isn't the night: Home keeps the sky and the colors of the hour.
  @Test(arguments: [(14, LightLevel.day), (18, .evening)])
  func aDaytimeLockByItselfLooksLikeTheHour(hour: Int, light: LightLevel) {
    var now = moment(hour, state: nightState)
    let until = now.now.addingTimeInterval(3 * 3600)
    now.lock = LockStatus(
      nightState, span: nil, apps: 3, unlocksLeft: 3, version: now.lock.version,
      daytime: [DaytimeOn(id: UUID(), name: "Study", until: until)])
    #expect(LightLevel.of(page(.home), now) == light)
  }
}
