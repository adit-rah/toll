import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Tonight's stars and a tilt of the phone (D169).
struct SkyTiltTests {

  @Test func theFarthestMovesMost() {
    let sky = TollConfig.defaults.sky
    #expect(sky.tonightTiltDust > sky.tonightTiltFaint)
    #expect(sky.tonightTiltFaint > sky.tonightTiltBright)
  }
}
