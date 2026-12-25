import Look
import Testing

@testable import StageRules

@Suite struct MendsTests {
  @Test(arguments: TextSize.allCases)
  func theTickStaysInsideItsBoxWithRoomAroundIt(_ text: TextSize) {
    let box = 22 * text.scale
    let room = (box - Fit.tick(in: box)) / 2
    #expect(room >= box * 0.15)
  }

  @Test func aSwitchKnobHoldsItsTick() {
    // The knob is the switch's height less the space around it.
    #expect(StageNumbers.knobTick <= (32 - 6) * 0.6)
  }

  @Test func whateverTheEdgeCutsIsUnderAFade() {
    for below in [2.0, 20, 56, 200] { #expect(Fit.fades(below: below)) }
    #expect(!Fit.fades(below: 0))
  }

  @Test(arguments: [311.0, 329, 345, 364])
  func wordsOnACardEndBeforeItsLight(_ width: Double) {
    for share in [StageNumbers.lightOnCard, Metrics.Light.centerOnTheRainyStreet] {
      let end = Metrics.widgetMargin + Fit.wordsOnCard(width: width, lightAt: share)
      #expect(end <= width * share - Metrics.Light.width / 2)
    }
  }
}
