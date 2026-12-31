import Look
import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct LeftoverMendsTests {
  /// It stepped twice a second: an hour later took six.
  @Test func holdingGoesAtTheIPhonesOwnPace() {
    var (now, steps) = (0.0, [Double]())
    while now < 2 {
      now += HeldStep.wait(after: now)
      steps.append(now)
    }
    #expect(steps[0] == 0.5 && steps.count { $0 < 1.05 } == 6)
    #expect(steps.count { $0 >= 1.55 } > steps.count { $0 >= 1.05 && $0 < 1.55 })
  }

  @Test func theLiftAfterAHoldIsNoStepMore() {
    var held = HeldStep()
    func isTap(_ sign: String, at seconds: Double) -> Bool { held.isTap(on: sign, at: seconds) }
    #expect(isTap("later", at: 0.1))
    held.stepped(on: "later", at: 0.5)
    #expect(!isTap("later", at: 0.55) && isTap("later", at: 0.8))
    held.stepped(on: "later", at: 1.5)
    // One step too many is taken back with the other sign, at once.
    #expect(isTap("sooner", at: 1.55))
  }

  @Test func aFingerHoldsFromTheFirstStepItMakesByStaying() {
    var finger = Finger()
    #expect(!finger.isHolding(at: 9))
    finger.cameDown(x: 1, y: 1, at: 10)
    #expect(!finger.isHolding(at: 10.2) && finger.isHolding(at: 10.5))
    finger.cameDown(x: 1, y: 1, at: 12)
    #expect(!finger.isHolding(at: 12.1))
  }
}
