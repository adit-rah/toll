import Foundation
import StageRules
import Testing

struct HeldPictureTests {
  let start = Date(timeIntervalSinceReferenceDate: 0)

  private func press() -> HeldPicture { HeldPicture(x: 200, y: 330, at: start) }

  @Test func aStillFingerHeldOpens() {
    var finger = press()
    finger.moved(x: 3, y: -4)
    #expect(finger.opens(lifted: start + 0.6))
  }

  @Test func aTapDoesNot() {
    #expect(!press().opens(lifted: start + 0.1))
  }

  @Test(arguments: [(0.0, -60.0), (0.0, 200.0), (-150.0, 0.0), (8.0, 8.0)])
  func aSwipeDoesNotHoweverSlow(x: Double, y: Double) {
    var finger = press()
    finger.moved(x: x, y: y)
    #expect(!finger.opens(lifted: start + 2))
  }

  @Test func comingBackToWhereItLandedIsStillASwipe() {
    var finger = press()
    finger.moved(x: 0, y: -80)
    finger.moved(x: 0, y: 0)
    #expect(!finger.opens(lifted: start + 2))
  }
}
