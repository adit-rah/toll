import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Tonight's stars and a tilt of the phone (D169).
struct SkyTiltTests {
  private let held = SkyTilt.Reading(right: 0.1, out: -0.6)

  private func tilted(to reading: SkyTilt.Reading, for seconds: Double, rate: Double = 30)
    -> SkyTilt
  {
    var tilt = SkyTilt()
    tilt.take(held, after: 0)
    for _ in 0..<Int(seconds * rate) { tilt.take(reading, after: 1 / rate) }
    return tilt
  }

  private func length(_ tilt: SkyTilt) -> Double {
    (tilt.x * tilt.x + tilt.y * tilt.y).squareRoot()
  }

  @Test func howeverThePhoneIsHeldIsStill() {
    #expect(length(tilted(to: held, for: 5)) == 0)
  }

  @Test func theSkyMovesAgainstTheTilt() {
    #expect(tilted(to: .init(right: 0.4, out: -0.6), for: 0.5).x < -0.2)
    #expect(tilted(to: .init(right: -0.2, out: -0.6), for: 0.5).x > 0.2)
    #expect(tilted(to: .init(right: 0.1, out: -0.9), for: 0.5).y > 0.2)
  }

  @Test func neverPastItsReach() {
    for right in [-1.0, 0, 1] {
      for out in [-1.0, 0, 1] {
        for seconds in [0.1, 0.5, 1, 3] {
          #expect(length(tilted(to: .init(right: right, out: out), for: seconds)) <= 1)
        }
      }
    }
  }

  @Test func settlesOnceThePhoneIsStillAgain() {
    #expect(length(tilted(to: .init(right: 0.4, out: -0.6), for: 60)) < 0.01)
  }

  @Test func theSameAtAnySensorRate() {
    let slow = tilted(to: .init(right: 0.4, out: -0.6), for: 1, rate: 30)
    let fast = tilted(to: .init(right: 0.4, out: -0.6), for: 1, rate: 60)
    #expect(abs(slow.x - fast.x) < 0.03)
  }

  /// D154's condition for depth in the sky: no star's light comes behind a word.
  @Test func noLightReachesAWord() {
    let sky = TollConfig.defaults.sky
    let largest = sky.tonightRadiusUpTo * 1.25
    let room = TonightSky.clearMargin
    #expect(largest * TonightSky.haloReach + sky.tonightTiltBright <= room + largest)
    #expect(sky.tonightTiltFaint < room)
    #expect(sky.tonightTiltDust < room)
  }

  @Test func theFarthestMovesMost() {
    let sky = TollConfig.defaults.sky
    #expect(sky.tonightTiltDust > sky.tonightTiltFaint)
    #expect(sky.tonightTiltFaint > sky.tonightTiltBright)
  }
}
