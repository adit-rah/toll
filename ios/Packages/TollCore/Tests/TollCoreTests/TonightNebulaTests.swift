import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Tonight's nebula (D145): it drifts a few points over tens of seconds and no further, and holds
/// still in Light, off screen, with Reduce Motion, in Low Power Mode and while Dusk is off.
struct TonightNebulaTests {
  let config = TollConfig.defaults

  /// Never further than the drift from its place, across or down.
  @Test func staysClose() {
    let reach = config.sky.tonightNebulaDrift
    for second in stride(from: 0.0, through: 600, by: 0.5) {
      for phase in [0.0, 1.7, 4.1] {
        let at = TonightNebula.drift(seconds: second, phase: phase)
        #expect(abs(at.x) <= reach + 1e-9)
        #expect(abs(at.y) <= reach * 0.6 + 1e-9)
      }
    }
  }

  /// Barely noticed: under a point a second at its fastest, and a frame's step is a tenth of a
  /// point or less, so the low frame rate never shows as steps.
  @Test func slow() {
    #expect(TonightNebula.topSpeed() < 1)
    let step = 1 / config.sky.tonightNebulaFrameRate
    var largest = 0.0
    for second in stride(from: 0.0, through: 140, by: step) {
      let a = TonightNebula.drift(seconds: second, phase: 0.4)
      let b = TonightNebula.drift(seconds: second + step, phase: 0.4)
      largest = max(largest, hypot(b.x - a.x, b.y - a.y))
    }
    #expect(largest <= 0.1)
    #expect(largest <= TonightNebula.topSpeed() * step + 1e-9)
  }

  /// It does move: a few points over tens of seconds.
  @Test func drifts() {
    let start = TonightNebula.drift(seconds: 0, phase: 0)
    let later = TonightNebula.drift(seconds: 15, phase: 0)
    #expect(hypot(later.x - start.x, later.y - start.y) > 3)
  }

  /// Moves only in Dark, on screen, with Reduce Motion and Low Power Mode off, and Dusk on.
  @Test func whenItMoves() {
    let sky = TonightSky(nights: 30)
    #expect(
      TonightNebula.moves(
        sky: sky, dark: true, onScreen: true, reduceMotion: false, lowPower: false))
    #expect(
      !TonightNebula.moves(
        sky: sky, dark: false, onScreen: true, reduceMotion: false, lowPower: false))
    #expect(
      !TonightNebula.moves(
        sky: sky, dark: true, onScreen: false, reduceMotion: false, lowPower: false))
    #expect(
      !TonightNebula.moves(
        sky: sky, dark: true, onScreen: true, reduceMotion: true, lowPower: false))
    #expect(
      !TonightNebula.moves(
        sky: sky, dark: true, onScreen: true, reduceMotion: false, lowPower: true))
    var off = sky
    off.nebula = false
    #expect(
      !TonightNebula.moves(
        sky: off, dark: true, onScreen: true, reduceMotion: false, lowPower: false))
  }

  /// While Dusk is off (D74's Off and D141's turned off) Tonight's snapshot shows no nebula.
  @Test func noneWhileOff() {
    var state = DuskState()
    state.trial.entitled = false
    let off = HomeSnapshot(state: state, log: [], now: date(2026, 12, 9, 22), calendar: london)
    #expect(!off.sky.nebula)
    let on = HomeSnapshot(state: DuskState(), log: [], now: date(2026, 12, 9, 22), calendar: london)
    #expect(on.sky.nebula)
  }
}
