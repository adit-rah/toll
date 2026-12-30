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

  @Test(arguments: TextSize.allCases)
  func whatAButtonConfirmsIsNeverOutOfSightUnderIt(_ text: TextSize) {
    let begin = PageButton("begin", word("Get started"), .main)
    let page = Page(
      PageID("p"), .whole, title: word("A plan"), main: begin, finePrint: word("You confirm."))
    let arranged = Arrangement.of(page, .evening, text)
    let said = Reading.page(page, arranged).map(\.label)
    #expect(arranged.fineFirst == text.isAccessibility)
    if text.isAccessibility {
      // Right above it, and scrolling with it.
      #expect(arranged.pinned.isEmpty)
      #expect(arranged.anchored == [.part(.note(word("You confirm."))), .buttons([begin])])
      #expect(said == ["A plan", "You confirm.", "Get started"])
    } else {
      #expect(arranged.pinned == [begin])
      #expect(said == ["A plan", "Get started", "You confirm."])
    }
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

  @Test func aListReadAwakeStartsAtTheTopAndLargeTextPutsTheButtonsFirst() {
    let help = page(.list, wayOut: .back, others: [PageButton("a", Phrase("Call"), .outline)])
    let usual = Arrangement.of(help, .awake, .large)
    let large = Arrangement.of(help, .awake, .accessibility3)
    #expect(usual.atTop && !usual.leadLast)
    #expect(large.leadLast)
    #expect(!Arrangement.of(page(.whole), .awake, .accessibility3).leadLast)
  }

  @Test func fewerWordsAreDrawnOnlyAtTheLargeSizes() {
    let phrase = Phrase("Play something to listen to", large: "Play something")
    #expect(phrase.drawn(atLargeText: false) == phrase.text)
    #expect(phrase.drawn(atLargeText: true) == "Play something")
    #expect(phrase.voice == phrase.text)
  }

  @Test func buttonsUnderAListStayPutOnlyWhileAllOfItShows() {
    #expect(Fit.buttonsStay(list: 400, buttons: 120, room: 600))
    #expect(!Fit.buttonsStay(list: 500, buttons: 120, room: 600))
    // Not measured yet: nothing is pinned over a list nobody has seen.
    #expect(!Fit.buttonsStay(list: 0, buttons: 0, room: 0))
  }

  @Test func aPageOfChoicesKeepsItsButtonsTogetherForTheStageToPlace() {
    let ask = page(
      .list, parts: [.choices(id: "c", [Choice("a", Phrase("One"))], chosen: [], many: true)],
      main: PageButton("go", Phrase("Continue"), .main),
      others: [PageButton("none", Phrase("None of these"), .outline)])
    let large = Arrangement.of(ask, .lists, .accessibility5)
    #expect(large.choosing)
    #expect(large.pinned.map(\.id) == ["go", "none"])
    #expect(!large.anchored.contains { if case .buttons = $0 { true } else { false } })
  }

  /// One extra line is no list to read first, so the main button is there from the start.
  @Test(arguments: [TextSize.large, .accessibility5])
  func aLineOnItsOwnLeavesTheButtonWhereItIs(_ text: TextSize) {
    let ask = page(
      .list, parts: [.choices(id: "c", [Choice("a", Phrase("One"))], chosen: [], many: false)],
      main: PageButton("go", Phrase("Use these times"), .main))
    let arranged = Arrangement.of(ask, .lists, text)
    #expect(!arranged.choosing && arranged.pinned.map(\.id) == ["go"])
    #expect(arranged.answers == nil)
  }

  @Test func aPairThatStacksAtTheLargestTextKeepsItsOrder() {
    let ask = page(
      .list, main: PageButton("well", Phrase("Well"), .main),
      others: [
        PageButton("badly", Phrase("Badly"), .main), PageButton("skip", Phrase("Skip")),
      ])
    let large = Arrangement.of(ask, .lists, .accessibility5)
    #expect(large.pinned.isEmpty)
    #expect(large.anchored.last == .buttons([ask.main].compactMap { $0 } + ask.others))
  }

  /// Windows are chosen from too: at large text a button held over them hides that they're there.
  @Test func atLargeTextNoButtonStandsOverWindowsStillToBeSeen() {
    let ask = page(
      .list, parts: [.windows(id: "w", [], chosen: .rooftops)],
      main: PageButton("hang", Phrase("Use Rooftops"), .main))
    #expect(Arrangement.of(ask, .lists, .accessibility5).choosing)
    #expect(!Arrangement.of(ask, .lists, .large).choosing)
  }

  /// What was at 1 is held over 3: the two it passed go up, and the rest stay.
  @Test func theRowsAFingerPassesMakeRoom() {
    #expect((0..<5).map { Fit.makesRoom($0, from: 1, to: 3) } == [0, 0, -1, -1, 0])
    #expect((0..<5).map { Fit.makesRoom($0, from: 3, to: 1) } == [0, 1, 1, 0, 0])
    #expect((0..<5).allSatisfy { Fit.makesRoom($0, from: 2, to: 2) == 0 })
  }
}
