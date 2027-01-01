import Foundation
import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct LightTests {
  @Test func theClockChoosesTheLightOfEveryPage() {
    #expect(LightLevel.of(page(.home), moment(9)) == .day)
    #expect(LightLevel.of(page(.home), moment(18, 20)) == .evening)
    // Just before 7:00 am this person is still locked, and the lock wins over the clock.
    #expect(LightLevel.of(page(.view), moment(6, 59)) == .locked)
    #expect(LightLevel.of(page(.view), moment(16, 59)) == .day)
    #expect(LightLevel.of(page(.view), moment(7)) == .day)
    #expect(LightLevel.of(page(.view), moment(17)) == .evening)
    #expect(LightLevel.of(page(.list), moment(12)) == .day)
    #expect(LightLevel.of(page(.list), moment(22)) == .evening)
  }

  @Test(arguments: [Page.Layout.list, .view, .home])
  func afterTheLockEveryPageIsTheLockedOne(layout: Page.Layout) {
    let locked = moment(1, 30, state: nightState)
    #expect(LightLevel.of(page(layout), locked) == .locked)
    // Whatever the window says: nothing after the lock is lit by another hour.
    let sky = SkyLook(.light, ground: RGB(0x3a4059), hour: .day)
    let colors = LightLevel.of(page(layout), locked).palette(page(layout), sky)
    #expect(colors.text == Hour.locked.text && colors.mainButton == Hour.locked.mainButton)
  }

  @Test func awakeAtNightAndPaperSayTheirOwn() {
    let locked = moment(1, 30, state: nightState)
    #expect(LightLevel.of(page(.view, light: .awakeAtNight), locked) == .awake)
    #expect(LightLevel.of(page(.list, light: .paper), locked) == .paper)
    let awake = page(.view, light: .awakeAtNight)
    #expect(LightLevel.awake.palette(awake, nil) == Palette(.locked))
    #expect(LightLevel.awake.isNight)
    #expect(!LightLevel.paper.isNight)
  }

  @Test func aFriendsPictureIsLitByTheirHour() {
    let look = WindowLook(window: .rooftops, shape: .plain, frame: .white)
    let theirs = Page(
      PageID("sam"), .view,
      picture: .friend(FriendWindow(look: look, hour: .day, lightIsOn: true)))
    #expect(LightLevel.of(theirs, moment(23)) == .day)
  }

  /// A friend past midnight turned this phone dark in the afternoon, and so did a daytime lock.
  @Test func onlyTheirOwnNightDimsThePhone() {
    let look = WindowLook(window: .rooftops, shape: .plain, frame: .white)
    let asleep = Page(
      PageID("sam"), .view,
      picture: .friend(FriendWindow(look: look, hour: .night, lightIsOn: false)))
    #expect(!LightLevel.isTheirNight(asleep, moment(16)))
    #expect(!LightLevel.isTheirNight(asleep, moment(21)))
    #expect(LightLevel.isTheirNight(asleep, moment(1, 30, state: nightState)))
    var study = moment(14, state: nightState)
    study.lock = LockStatus(
      nightState, span: nil, apps: 3, unlocksLeft: 3, version: study.lock.version,
      daytime: [
        DaytimeOn(id: UUID(), name: "Study", until: study.now.addingTimeInterval(3 * 3600))
      ])
    #expect(!LightLevel.isTheirNight(page(.home), study))
    // A page for reading goes black at night too, and so does the one for someone awake with no lock.
    #expect(LightLevel.isTheirNight(page(.list, light: .paper), moment(1, 30, state: nightState)))
    #expect(LightLevel.isTheirNight(page(.view, light: .awakeAtNight), moment(2)))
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

  @Test func aPageForReadingIsTheSameInEveryView() {
    let sky = SkyLook(.light, ground: RGB(0x142a42), hour: .late)
    #expect(LightLevel.evening.palette(page(.list), sky) == Palette(.late))
    #expect(LightLevel.evening.palette(page(.view), sky) == Palette(.late, land: RGB(0x142a42)))
  }

  @Test func aPageThatSaysHowFarTheEveningIsTakesThatHour() {
    let sky = SkyLook(.light, hour: .day)
    let later = Page(PageID("times"), .list, evening: 0.5)
    #expect(LightLevel.day.palette(later, sky) == Palette(.evening(0.5)))
  }
}

/// Dark words came over a sky that was still night, and couldn't be read.
@Test func wordsOnTheSkyTakeItsInkOnceItReadsThere() {
  func turning(_ ink: SkyInk, from before: SkyInk, reads: Double, waits: Bool) -> SkyLook {
    SkyLook(
      ink,
      turn: .init(begins: 0, ends: 0.5, before: before, reads: reads, wordsWait: waits))
  }
  let morning = turning(.dark, from: .locked, reads: 0.4, waits: true)
  #expect(!morning.showsWords(turned: false) && morning.ink(turned: false) == .locked)
  #expect(morning.wordsInk(turned: false) == .dark)
  #expect(morning.showsWords(turned: true) && morning.ink(turned: true) == .dark)
  // Light words stay in sight and only get dimmer.
  let evening = turning(.locked, from: .light, reads: 0.9, waits: false)
  #expect(evening.showsWords(turned: false) && evening.wordsInk(turned: false) == .light)
  let atOnce = turning(.locked, from: .light, reads: 0, waits: false)
  #expect(atOnce.ink(turned: false) == .locked)
  #expect(SkyLook(.dark).ink(turned: false) == .dark && SkyLook(.dark).showsWords(turned: false))
}
