import Foundation
import Promises
import Testing

@testable import WindowEngine

/// The hour turns as one thing, and words on the sky are read at each step of it or aren't there yet.
@Suite struct HourTurnTests {
  private static let tap = ContinuousClock.now
  /// Dark words in the morning and on a summer evening, and light ones after that.
  private static let hours = [(12, 6), (6, 7), (6, 19), (6, 20), (12, 22)]

  private func turn(_ kind: Arrival, _ at: Double = 0) -> Arrival.Turn {
    .init(kind, began: Self.tap.advanced(by: .seconds(at)), seconds: kind == .set ? 6 : 3.2)
  }

  private func arriving(
    _ window: WindowID, _ month: Int, _ hour: Int, _ turns: [Arrival.Turn]
  ) -> Arriving {
    let time = { Nights.toronto($0, $1, 30, month: month) }
    let night = Span(lock: time(23, 23), unlock: time(24, 7))
    let facts = Nights.facts(window, time(23, hour), span: night)
    return Arriving(turns, evening: facts, night: facts, stood: .clock)
  }

  @Test(arguments: Nights.windows, [Nights.home, Nights.smallHome])
  func wordsAreReadAtEachStep(window: WindowID, page: Placement) throws {
    for (month, hour) in Self.hours {
      for turns in [
        [turn(.set)], [turn(.rise)], [turn(.set), turn(.rise, 1)], [turn(.set), turn(.rise, 4)],
      ] {
        for fades in [false, true] {
          let arriving = arriving(window, month, hour, turns)
          var page = page
          page.night = turns.last?.kind == .set
          let (evening, night) = (arriving.evening(on: page), arriving.night(on: page))
          let hourTurn = try #require(arriving.hour(on: page, fades: fades))
          let sky = TurningSky(
            turns, evening: evening, night: night, page: nil, page.words, fades: fades)
          let new = turns.last?.kind == .set ? night.ink : evening.ink
          // On the smallest iPhone one still picture has 4.1 in the corner of its last line.
          let still = [
            sky.contrast(of: new, after: sky.seconds),
            turns.count == 1 ? sky.contrast(of: hourTurn.before, after: 0) : 21,
          ]
          let least = still.reduce(Tuning.contrast, min)
          #expect(least > 4)
          for step in 0...Int(sky.seconds * 60) {
            let now = Double(step) / 60
            if now < hourTurn.reads, hourTurn.wordsWait { continue }
            let ink = now < hourTurn.reads ? hourTurn.before : new
            #expect(
              sky.contrast(of: ink, after: now) >= least,
              "\(window) \(hour) \(turns.count) \(fades) \(now)")
          }
          // Nobody waits long for the time their apps open.
          #expect(!hourTurn.wordsWait || hourTurn.reads <= 0.7)
        }
      }
    }
  }

  /// Light words that stay light needn't be gone while the evening ends.
  @Test func lightWordsNeverWait() throws {
    let locks = arriving(.rooftops, 12, 22, [turn(.set)])
    var goodnight = Nights.home
    goodnight.night = true
    let hour = try #require(locks.hour(on: goodnight, fades: false))
    // The page that locked goes as it is.
    #expect(locks.hour(on: Nights.home, fades: false) == nil)
    #expect(hour.before == .light && !hour.wordsWait)
    #expect(hour.begins > 2 && hour.ends < 5)
  }

  @Test func inTheMorningTheWordsComeWithTheDay() throws {
    let up = arriving(.rooftops, 12, 6, [turn(.rise)])
    let hour = try #require(up.hour(on: Nights.home, fades: false))
    #expect(hour.before == .locked && hour.wordsWait)
    #expect(hour.reads > hour.begins && hour.reads <= hour.ends)
  }
}
