import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D140: the breath felt instead of heard. One slow swell each in-breath, the tone's breath and
/// minutes, fading away with it at the end; the choice is kept.
struct BreathWithoutSoundTests {
  @Test func oneSwellEachInBreathNoneOverTheEnd() throws {
    let breath = Breath(minutes: 3)
    let swells = breath.swells(peak: 0.5)
    // 180 s of 10 s breaths: 18 in-breaths, each 4.5 s from the bottom of a breath.
    #expect(swells.count == 18)
    #expect(swells.map(\.start) == (0..<18).map { Double($0) * breath.cycle })
    #expect(swells.allSatisfy { $0.length == breath.inhale })
    #expect(swells.allSatisfy { $0.start + $0.length <= breath.length })
    // The tone has come in by the first top (3 s); the last fades with it, over its 15 s.
    let first = try #require(swells.first)
    let last = try #require(swells.last)
    #expect(first.peak == 0.5)
    #expect(swells[9].peak == 0.5)
    #expect(last.peak < 0.5)
    #expect(swells.allSatisfy { $0.peak > 0 && $0.peak <= 0.5 })
  }

  @Test func eachSwellRisesWithTheBreath() throws {
    let curve = Breath(minutes: 3).swellCurve(points: 8)
    #expect(curve.count == 8)
    #expect(curve.first?.time == 0 && curve.first?.value == 0)
    let top = try #require(curve.last)
    #expect(top.time == 1)
    #expect(top.value > 0.99)
    #expect(zip(curve, curve.dropFirst()).allSatisfy { $0.value <= $1.value })
  }

  @Test func theChoiceIsKept() {
    var s = setUp()
    var helpers = s.helpers
    helpers.silent = true
    #expect(apply(.helpers(helpers), &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.helpers.silent)
    let again = DuskStore.decode(try! DuskStore.encoder.encode(s))
    #expect(again.helpers.silent)
    #expect(Copy.Helpers.breathLength(3, silent: true) == "Breathing, without sound · 3 min")
  }
}
