import Testing

@testable import Lock
@testable import TollCore

/// #207, D123: the Dawn screen's words turn upright for how the phone stands.
struct DawnUprightTests {
  @Test func eachStandTurnsTheWordsUpright() {
    let start = DawnUpright.portrait
    #expect(start.next(.portrait).degrees == 0)
    #expect(start.next(.topLeft).degrees == 90, "its top to the left: a clockwise quarter turn")
    #expect(start.next(.upsideDown).degrees == 180)
    #expect(start.next(.topRight).degrees == 270)
    #expect(start.next(.topLeft).sideways && start.next(.topRight).sideways)
    #expect(!start.sideways && !start.next(.upsideDown).sideways)
  }

  @Test func lyingFlatKeepsTheLastStand() {
    let onAStand = DawnUpright.portrait.next(.topRight)
    #expect(onAStand.next(.flat) == onAStand)
    #expect(DawnUpright.portrait.next(.flat) == .portrait, "no reading yet: upright as drawn")
    #expect(onAStand.next(.flat).next(.portrait) == .portrait)
  }
}
