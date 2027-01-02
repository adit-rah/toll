import Foundation
import Look
import Promises
import StandIns
import Testing

@testable import StageRules

@Suite struct WindowLifeTests {
  /// It moved only on Tonight and where a window is chosen, so setup's smoke stood still.
  @Test func theViewIsAliveOnEveryPageUntilTheLock() {
    for id in ["tonight", "windows", "window-view", "setup-times", "ready"] {
      let light = LightLevel.of(page(.view, id: id), moment(18))
      #expect(WindowLife.moves(light), "\(id)")
    }
    let night = LightLevel.of(page(.home, id: "tonight"), moment(1, 30, state: nightState))
    #expect(!WindowLife.moves(night))
  }

  @Test func movingDetailsOffStopsIt() {
    #expect(WindowLife.alive(true, movingDetails: true, lowPower: false))
    #expect(!WindowLife.alive(true, movingDetails: false, lowPower: false))
    #expect(!WindowLife.alive(true, movingDetails: true, lowPower: true))
  }

  @Test func holdingThePictureOpensWindowsButNotAtNight() {
    let tonight = page(.home, id: "tonight")
    #expect(WindowLife.held(tonight, moment(18)) == PageID("windows"))
    #expect(WindowLife.held(tonight, moment(1, 30, state: nightState)) == nil)
    #expect(WindowLife.held(page(.list, id: "settings"), moment(18)) == nil)
  }
}
