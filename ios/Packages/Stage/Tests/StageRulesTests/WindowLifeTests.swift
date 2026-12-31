import Foundation
import Look
import Promises
import StandIns
import Testing

@testable import StageRules

@Suite struct WindowLifeTests {
  @Test func theSmallLifeMovesWhereAWindowIsChosen() {
    #expect(WindowLife.moves(page(.home, id: "tonight")))
    #expect(WindowLife.moves(page(.view, id: "windows")))
    #expect(WindowLife.moves(page(.view, id: "window-view")))
    #expect(!WindowLife.moves(page(.list, id: "settings")))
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
