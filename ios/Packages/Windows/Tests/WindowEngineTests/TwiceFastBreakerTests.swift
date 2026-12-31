import Foundation
import Promises
import Testing

@testable import WindowEngine

/// Locked, undone and locked again before the light is anywhere, as someone half asleep does.
@Suite struct TwiceFastBreakerTests {
  private static let tap = ContinuousClock.now
  private static let hours = [(12, 6), (6, 7), (3, 17), (6, 19), (6, 20), (9, 19), (12, 22)]

  private func turns(_ at: [Double]) -> [Arrival.Turn] {
    at.enumerated().map { place, seconds in
      let kind: Arrival = place.isMultiple(of: 2) ? .set : .rise
      return .init(
        kind, began: Self.tap.advanced(by: .seconds(seconds)), seconds: kind == .set ? 6 : 3.2)
    }
  }

  /// When each tap comes, in seconds after the first.
  private static let taps: [[Double]] = [
    [0, 0], [0, 0.2], [0, 0.5], [0, 1], [0, 2.3], [0, 3], [0, 5], [0, 0.4, 0.8], [0, 0.4, 2],
    [0, 3, 3.3], [0, 5, 5.4], [0, 5, 6.5], [0, 0.4, 0.8, 1.2], [0, 5, 6, 6.5],
  ]

  private func arriving(
    _ window: WindowID, _ month: Int, _ hour: Int, _ turns: [Arrival.Turn]
  ) -> Arriving {
    let time = { Nights.toronto($0, $1, 30, month: month) }
    let night = Span(lock: time(23, 23), unlock: time(24, 7))
    let facts = Nights.facts(window, time(23, hour), span: night)
    return Arriving(turns, evening: facts, night: facts, stood: .clock)
  }

  /// The colors of the page begin to turn before they have turned.
  @Test(arguments: taps) func theColorsBeginBeforeTheyEnd(_ taps: [Double]) throws {
    for (month, hour) in Self.hours {
      let arriving = arriving(.rooftops, month, hour, turns(taps))
      var page = Nights.home
      page.night = taps.count.isMultiple(of: 2) == false
      let turn = try #require(arriving.hour(on: page))
      #expect(turn.begins <= turn.ends, "\(hour): \(turn.begins) to \(turn.ends)")
    }
  }

  /// Whatever came before, the words that show can be read, or are not there yet.
  @Test(arguments: taps) func wordsAreRead(_ taps: [Double]) throws {
    let turns = turns(taps)
    for window in Nights.windows {
      for (month, hour) in Self.hours {
        for home in [Nights.home, Nights.smallHome] {
          let arriving = arriving(window, month, hour, turns)
          var page = home
          page.night = turns.last?.kind == .set
          let (evening, night) = (arriving.evening(on: page), arriving.night(on: page))
          let turn = try #require(arriving.hour(on: page))
          let sky = TurningSky(turns, evening: evening, night: night, page: nil, page.words)
          let new = page.night ? night.ink : evening.ink
          let still = TurningSky(
            [turns[0]], evening: evening, night: night, page: nil, page.words)
          // One still picture has 4.2 in the corner of its last line.
          let least =
            [
              Tuning.contrast, sky.contrast(of: new, after: sky.seconds),
              still.contrast(of: evening.ink, after: 0),
            ].reduce(21, min) - 0.01
          var worst = (21.0, 0.0)
          for step in 0...Int(sky.seconds * 30) {
            let now = Double(step) / 30
            if now < turn.reads, turn.wordsWait { continue }
            let read = sky.contrast(of: now < turn.reads ? turn.before : new, after: now)
            if read < worst.0 { worst = (read, now) }
          }
          #expect(worst.0 >= least, "\(window) \(month)/\(hour) \(worst) reads \(turn.reads)")
        }
      }
    }
  }

  /// Undone before the light has moved, the page's words have the evening's ink from the start.
  @Test func undoneAtOnceTheWordsNeverWait() throws {
    for (month, hour) in Self.hours {
      let turn = try #require(
        arriving(.rooftops, month, hour, turns([0, 0])).hour(on: Nights.home))
      #expect(turn.reads == 0 && !turn.wordsWait, "\(hour)")
    }
  }

  /// Nothing in the sky jumps as the next tap comes.
  @Test(arguments: taps, [false, true]) func nothingJumps(_ taps: [Double], inkTurns: Bool) {
    let turns = turns(taps)
    for place in 1..<max(turns.count, 2) {
      guard place < turns.count, let began = turns[place].began else { continue }
      let before = Arrival.frame(of: Array(turns[..<place]), at: began, inkTurns: inkTurns)
      let after = Arrival.frame(of: Array(turns[...place]), at: began, inkTurns: inkTurns)
      #expect(abs(before.down - after.down) < 0.01 && abs(before.night - after.night) < 0.01)
      #expect(abs(before.stars - after.stars) < 0.01 && abs(before.light - after.light) < 0.01)
    }
  }
}
