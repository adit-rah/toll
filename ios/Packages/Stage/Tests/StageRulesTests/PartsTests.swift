import Foundation
import Promises
import Testing

@testable import StageRules

private enum ColdPage: Feature {
  static let pages = [PageID("shop"), .tonight]
  static func start(_ page: PageID, _ now: Snapshot) -> Int { 0 }
  static func page(_ id: PageID, _ state: Int, _ now: Snapshot) -> Page { Page(id, .list) }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout Int, _ now: Snapshot)
    -> [PageStep]
  { [] }
}

@Suite struct PartsTests {
  let night = moment(1, 30, state: nightState)
  let look = WindowLook(window: .openSea, shape: .round, frame: .blue)

  private func faults(_ part: Part) -> [String] {
    HalfAsleep.faults(page(.list, wayOut: .close, parts: [part]), night)
  }

  @Test func whatAsksForWorkOrIsNewStaysOutOfTheNight() {
    let parts: [Part] = [
      .timePicker(id: "t", name: word("Wake"), value: TimeOfDay(7, 0)),
      .dayPicker(id: "d", name: word("Day"), value: night.now, from: night.now),
      .listening(word("Listening")), .progress(done: 3, of: 7, spoken: word("3 of 7")),
      .shapes(id: "s", [Choice("arch", word("Arch"))], chosen: .arch),
      .frameColors(id: "c", [FrameColor(.red, word("Red"))], chosen: .red),
      .linkPreview(
        FriendWindow(look: look, hour: .evening, lightIsOn: true), title: word("T"),
        detail: word("D")),
      .group(word("G"), [Row("r", word("R"), end: .toggle(true))]),
    ]
    for part in parts { #expect(faults(part).count == 1, "\(part)") }
  }

  @Test func wordsAndListsOfWordsMayBeThere() {
    #expect(faults(.steps([word("Sit somewhere dim.")])) == [])
    #expect(faults(.bullets([word("No alarms")])) == [])
    let goodnight = Page(
      PageID("p"), .whole, wayOut: .anywhere(word("Tap anywhere to close")),
      title: word("Goodnight."))
    #expect(HalfAsleep.faults(goodnight, night) == [])
  }

  @Test func finePrintIsHeldToTheClockRule() {
    let late = Page(
      PageID("p"), .whole, wayOut: .close, finePrint: word("Unlocked until 1:21 am."))
    #expect(HalfAsleep.faults(late, night).count == 1)
  }

  @Test func theNewPartsAreSaidInOrder() {
    let page = Page(
      PageID("p"), .list, wayOut: .anywhere(word("Tap anywhere to close")),
      parts: [
        .steps([word("Touch and hold."), word("Tap Edit.")]),
        .warning(
          word("Don’t drive."), detail: word("Sleep first."),
          action: PageButton("maps", word("Show me transit"))),
        .frameColors(id: "c", [FrameColor(.red, word("Red"))], chosen: .red),
      ], finePrint: word("Nobody is told."))
    let said = Reading.page(page, .of(page, .lists, .large)).map(\.label)
    #expect(
      said == [
        "1, Touch and hold", "2, Tap Edit", "Don’t drive, Sleep first", "Show me transit", "Red",
        "Nobody is told.", "Tap anywhere to close",
      ])
  }

  @Test func oneFilledAndOneOutlineShareALineOnlyWhenAsked() {
    func pair(beside: Bool) -> Page {
      Page(
        PageID("p"), .home, main: PageButton("add", word("Add free time"), .main),
        others: [PageButton("end", word("End free time"), .outline)], beside: beside)
    }
    let asked = pair(beside: true)
    let not = pair(beside: false)
    #expect(Arrangement.of(asked, .evening, .large).sideBySide)
    #expect(!Arrangement.of(not, .evening, .large).sideBySide)
    #expect(!Arrangement.of(asked, .evening, .accessibility5).sideBySide)
  }

  @Test func dashesAtTheEndSitAboveTheButton() {
    let dashes = Part.progress(done: 3, of: 7, spoken: word("3 of 7"))
    let learn = page(.above, parts: [.words(word("A lot of coffee.")), dashes], main: lockButton)
    let arranged = Arrangement.of(learn, .day, .large)
    #expect(arranged.anchored == [.part(dashes)])
  }

  @Test func aSecondTapWaitsForTheFirst() {
    var underway = Underway()
    let first = underway.start(.tap("lock"))
    let again = underway.start(.tap("lock"))
    let other = underway.start(.choose("q", "a"))
    let typed = underway.start(.type("f", "a"))
    underway.finish(.tap("lock"))
    let after = underway.start(.tap("lock"))
    #expect([first, again, other, typed, after] == [true, false, false, true, true])
    let step = underway.start(.step("s", 1))
    let held = underway.start(.step("s", 1))
    #expect(step && !held)
  }

  @Test func undoIsDrawnAgainTheSecondItEnds() {
    let now = night.now
    let undo = Part.undo(id: "u", word("Undo"), until: now.addingTimeInterval(0.4))
    #expect(abs(Wake.after(page(.list, parts: [undo]), now) - 0.4) < 0.001)
    #expect(Wake.after(page(.list), now) == StageNumbers.redraw)
  }

  @Test func aPictureNeverLightsTheNight() {
    let noon = Page.Picture.window(.openSea, at: TimeOfDay(12))
    #expect(NightPicture.shown(noon, night: true) == nil)
    #expect(NightPicture.shown(noon, night: false) == noon)
    let friend = Page.Picture.friend(FriendWindow(look: look, hour: .day, lightIsOn: false))
    #expect(NightPicture.isShaded(friend, night: true))
  }

  @Test func aSidewaysSwipeIsNotAPullToLock() {
    #expect(!LockDrag(100, across: 80).locks)
    #expect(LockDrag(100, across: 20).locks)
  }

  @Test func aBackWithNowhereToGoOpensTonight() throws {
    var journey = try #require(
      Journey(FeatureList().adding(ColdPage.self), at: PageID("shop"), night))
    journey.back()
    #expect(journey.pageID == .tonight)
  }

  @Test func theCornerButtonComesDownAfterTheLock() {
    let help = Page(PageID("p"), .list, wayOut: .close, corner: PageButton("h", word("Help")))
    #expect(Arrangement.of(help, .locked, .large).corner == nil)
    #expect(!Arrangement.of(help, .locked, .large).anchored.isEmpty)
    #expect(Arrangement.of(help, .lists, .large).corner != nil)
  }

  @Test func windowsAreAsManyAcrossAsThePageAsks() {
    func across(_ showing: WindowShowing, _ text: TextSize) -> Int {
      Fit.windowColumns(count: 6, anyDetail: false, showing: showing, text)
    }
    #expect(across(.auto, .large) == 1)
    #expect(across(.grid, .large) == 3)
    #expect(across(.grid, .accessibility3) == 1)
    #expect(across(.pictures, .accessibility3) == 3)
  }
}
