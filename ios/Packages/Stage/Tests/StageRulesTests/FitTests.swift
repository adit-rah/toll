import Look
import Promises
import Testing

@testable import StageRules

@Suite struct FitTests {
  @Test func steppersStandBesideEachOtherUntilWordsGrow() {
    #expect(!Fit.stackSteppers(count: 2, width: 342, .large))
    #expect(Fit.stackSteppers(count: 2, width: 342, .accessibility1))
    #expect(Fit.stackSteppers(count: 2, width: 327, .accessibility5))
    #expect(!Fit.stackSteppers(count: 1, width: 327, .accessibility5))
  }

  @Test func aBarOfChoicesStacksWhenItsWordsDoNotFit() {
    let hours = ["6 pm", "10 pm", "Locked", "7 am"]
    #expect(!Fit.stackSegments(hours, width: 342, .large))
    #expect(Fit.stackSegments(hours, width: 327, .accessibility3))
    #expect(!Fit.stackSegments(["Picture", "6-second film"], width: 327, .large))
  }

  @Test func aWindowTakesWhatRoomThereIs() {
    #expect(Fit.windowInRoom(0) == nil)
    #expect(Fit.windowInRoom(60) == nil)
    #expect((Fit.windowInRoom(210) ?? 0) > 150)
    let at = TimeOfDay(22)
    let words = Phrase("Open sea")
    let one = Page(
      PageID("a"), .whole, title: words, picture: .window(.openSea, at: at))
    let none = Page(PageID("b"), .whole, title: words)
    #expect(Fit.isAboutWindow(one) && !Fit.isAboutWindow(none))
  }

  @Test func thePictureGivesUpHeightFirstThenGoes() {
    #expect(Fit.pictureHeight(screen: 844, .large) == 309)
    #expect(Fit.pictureHeight(screen: 956, .large) == 309)
    #expect(Fit.pictureHeight(screen: 667, .large) == 132)
    #expect(Fit.pictureHeight(screen: 568, .large) == 120)
    #expect(Fit.pictureHeight(screen: 844, .xxxLarge) < 309)
    #expect(Fit.pictureHeight(screen: 844, .accessibility1) == 96)
    #expect(Fit.pictureHeight(screen: 844, .accessibility5) == 0)
  }

  @Test func aSampleWidgetIsLowerOnTheSmallestIPhone() {
    #expect(Fit.sampleHeight(screen: 667) == 112)
    #expect(Fit.sampleHeight(screen: 812) == 158 && Fit.sampleHeight(screen: 844) == 158)
  }

  @Test func aTimeOnAWidgetIsItsLargeLine() {
    for time in ["11:10\u{a0}pm", "7:00 am", "midnight", "noon"] {
      #expect(Fit.isTime(Phrase(time)), "\(time)")
    }
    for words in ["You’ll see them at 7:00 am.", "Tomorrow", ""] {
      #expect(!Fit.isTime(Phrase(words)), "\(words)")
    }
  }

  @Test func wordsOnTheSkyStayClearOfTheLight() {
    let narrow = Fit.wordsOnSky(screen: 390, lightIsUp: true, lightAt: Metrics.Light.center)
    #expect(narrow + Metrics.margin <= 390 * 0.8 - 15 - 7)
    #expect(Fit.wordsOnSky(screen: 390, lightIsUp: false, lightAt: 0.8) == 342)
  }

  @Test func theTimeGoesAboveTheNameAtTheFirstAccessibilitySize() {
    #expect(!Fit.timeAboveName(.xxxLarge))
    #expect(Fit.timeAboveName(.accessibility1))
  }

  @Test func theLowestButtonEndsThirtyFourFromTheBottom() {
    #expect(Fit.bottomPadding(safeBottom: 34) == 0)
    #expect(Fit.bottomPadding(safeBottom: 0) == 16)
  }

  @Test func aDraggedRowStaysInItsList() {
    #expect(Fit.moveTarget(from: 1, dragged: 110, row: 52, count: 5) == 3)
    #expect(Fit.moveTarget(from: 1, dragged: -500, row: 52, count: 5) == 0)
    #expect(Fit.moveTarget(from: 4, dragged: 500, row: 52, count: 5) == 4)
    #expect(Fit.moveTarget(from: 2, dragged: 20, row: 52, count: 5) == 2)
  }

  @Test func windowsAreAGridWhenEachHasSomethingToSay() {
    #expect(Fit.windowColumns(count: 3, anyDetail: false, .large) == 1)
    #expect(Fit.windowColumns(count: 3, anyDetail: true, .large) == 3)
    #expect(Fit.windowColumns(count: 4, anyDetail: true, .large) == 2)
    #expect(Fit.windowColumns(count: 4, anyDetail: true, .accessibility5) == 1)
    #expect(Fit.friendColumns(.accessibility1) == 1)
  }

  @Test func theWordsChangePastEightyPoints() {
    #expect(!LockDrag(80).pastTheLine)
    #expect(LockDrag(81).locks)
    #expect(LockDrag(-40).points == 0)
    #expect(LockDrag(37).points == 37)
  }

  @Test func textSizesMatchTheSizesToPass() {
    #expect(TextSize.xxxLarge.scale == 1.35)
    #expect(TextSize.accessibility5.scale == 3.12)
    #expect(TextSize.allCases.map(\.scale) == TextSize.allCases.map(\.scale).sorted())
  }

  @Test func aListCloseUnderTheWordsBringsItsOwnGround() {
    // A small phone, and a large one.
    #expect(Fit.listNeedsGround(wordsEnd: 140, listTop: 248))
    #expect(!Fit.listNeedsGround(wordsEnd: 190, listTop: 437))
  }
}
