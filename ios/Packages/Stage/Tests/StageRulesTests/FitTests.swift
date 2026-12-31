import Look
import Pages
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

  @Test func aSampleWidgetIsLowerOnTheSmallestIPhone() {
    #expect(Fit.sampleHeight(screen: 667) == StageNumbers.shortSample)
    #expect(Fit.sampleHeight(screen: 812) == StageNumbers.sample)
  }

  @Test func theTimeGoesAboveTheNameAtTheFirstAccessibilitySize() {
    #expect(!Fit.timeAboveName(.xxxLarge))
    #expect(Fit.timeAboveName(.accessibility1))
  }

  @Test func aDraggedRowStaysInItsList() {
    #expect(Fit.moveTarget(from: 1, dragged: 110, row: 52, count: 5) == 3)
    #expect(Fit.moveTarget(from: 1, dragged: -500, row: 52, count: 5) == 0)
    #expect(Fit.moveTarget(from: 4, dragged: 500, row: 52, count: 5) == 4)
    #expect(Fit.moveTarget(from: 2, dragged: 20, row: 52, count: 5) == 2)
  }

  @Test func windowsAreAGridWhenEachHasSomethingToSay() {
    #expect(Fit.windowColumns(.auto, .large) == 3)
    #expect(Fit.windowColumns(.auto, .accessibility5) == 1)
    #expect(Fit.windowColumns(.pictures, .accessibility5) == 3)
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
}

@Suite struct ManyNightsTests {
  @Test func manyNightsStandBesideTheirTimesWhileThereIsRoom() {
    #expect(Fit.nightsBesideTimes(width: 345, .large))
    #expect(Fit.nightsBesideTimes(width: 327, .large))
    #expect(!Fit.nightsBesideTimes(width: 345, .accessibility3))
  }
}
