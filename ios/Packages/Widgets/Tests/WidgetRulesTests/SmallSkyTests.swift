import Foundation
import Promises
import StandIns
import Testing
import WidgetRules
import WindowEngine

/// The widest times at the size they're set in, measured from the app's font: "10:00 pm" and, on a
/// 24-hour clock, "00:00". "10:44 pm" is 111 and "12:44 am" 107.
private let widest = [112.1, 92.8]

/// The small widget's words and light are ten points apart, whatever time it reads.
@Test(arguments: [141.0, 148, 155, 158, 170])
func theSmallOnesLightIsClearOfTheWidestTime(side: Double) throws {
  let person = People.losesTrack
  let facts = { (now: Date) in
    WindowFacts(
      window: .rooftops, now: now,
      span: Span(lock: at(23), unlock: at(7).addingTimeInterval(86_400)),
      sky: .toronto, moves: false)
  }
  for now in [at(18, 20), at(21), at(22, 30)] {
    func light(_ words: [Box]) throws -> Box {
      let placement = Placement(
        width: side, height: side, style: .widget, words: words, lightMargin: SmallSky.edge)
      let drawn = WindowEngine().draw(facts(now), placement).below
      let found = drawn.filter { $0.role == .light }.map(\.outline.bounds)
      return try #require(found.min { $0.x < $1.x }, "no light at \(person.calendar.timeZone)")
    }
    let free = try light([])
    for time in widest {
      let room = SmallSky.room(lightLeft: free.x) ?? side - 2 * SmallSky.edge
      // As the widget gives it to the window: its words, and below them what's still to be clear.
      let words = Box(
        x: SmallSky.edge, y: 6, width: min(time, room),
        height: 75 + SmallSky.clearOfLight - 5)
      let shown = try light([words])
      let beside = shown.x - (words.x + words.width)
      let below = shown.y - (words.y + 75)
      #expect(beside >= SmallSky.clearOfLight || below >= SmallSky.clearOfLight, "\(time)")
      #expect(shown.width == free.width, "never smaller")
      // And the time itself is never set much smaller than it is.
      #expect(words.width / time >= 0.69)
    }
  }
}
