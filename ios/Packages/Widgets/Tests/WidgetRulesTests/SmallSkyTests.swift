import Foundation
import Promises
import StandIns
import Testing
import WidgetRules
import WindowEngine

/// Times from the narrowest to the widest, on both clocks.
private let times = [
  "1:11 am", "7:00 am", "7:30 am", "11:10 pm", "2:50 pm", "8:00 pm", "12:30 am", "10:44 pm",
  "10:00 pm", "7:00", "23:10", "00:00",
]

/// The small and the wide widgets of the smallest iPhone, the usual one and a large one.
private let sizes: [(width: Double, height: Double)] = [
  (141, 141), (148, 148), (155, 155), (158, 158), (170, 170), (321, 148), (338, 158), (364, 170),
]

/// The widths the rule goes by are the font's own.
@Test(arguments: times)
func aTimesWidthIsTheFontsOwn(time: String) throws {
  var font = 0.0
  for (index, part) in time.split(separator: " ").enumerated() {
    let counts = index > 0
    let wide = Figtree.width(
      String(part), Figtree.medium, size: counts ? 17 : 34, tracking: counts ? 0 : -0.022)
    font += try #require(wide) + (counts ? 34 * 0.07 : 0)
  }
  #expect(abs(SmallSky.width(of: time) - font) < 0.5, "\(time)")
}

/// The light stays at the hour's height beside every time that can stand beside it, goes below only
/// the others, and never touches the words.
@Test(arguments: sizes.indices)
func theLightIsBesideTheTimeOrBelowItAndNeverOnIt(index: Int) throws {
  let (side, height) = sizes[index]
  let small = side < 180
  let facts = { (now: Date) in
    WindowFacts(
      window: .rooftops, now: now,
      span: Span(lock: at(23), unlock: at(7).addingTimeInterval(86_400)), sky: .toronto,
      moves: false)
  }
  for now in [at(18, 20), at(21), at(22, 30)] {
    func light(_ words: [Box]) throws -> Box {
      let placement = Placement(
        width: side, height: height, style: .widget, words: words,
        lightMargin: small ? SmallSky.edge : nil)
      let drawn = WindowEngine().draw(facts(now), placement).below
      let found = drawn.filter { $0.role == .light }.map(\.outline.bounds)
      return try #require(found.min { $0.x < $1.x }, "no light")
    }
    let free = try light([])
    // The words' foot moves the land a little, so the hour's height is taken with words as deep
    // and nowhere near the light.
    let foot = 40 + (small ? SmallSky.clearOfLight - 5 : 0)
    let clear = try light([Box(x: SmallSky.edge, y: 34, width: 1, height: foot)])
    for time in times {
      let wide = SmallSky.width(of: time)
      let room = SmallSky.room(lightLeft: free.x, time: wide)
      // As the widget gives it to the window: the time, and below it what's still to be clear.
      let words = Box(
        x: SmallSky.edge, y: 34, width: min(wide, room ?? side - 2 * SmallSky.edge),
        height: foot)
      let shown = try light([words])
      let beside = shown.x - (words.x + words.width)
      let below = shown.y - (words.y + 40)
      #expect(shown.width == free.width && shown.height == free.height, "never smaller")
      if room == nil {
        #expect(below >= SmallSky.clearOfLight, "\(time) at \(side)")
      } else {
        // Beside it, at the height the hour has it.
        #expect(beside >= SmallSky.clearOfLight - 0.01 && shown.y == clear.y, "\(time) at \(side)")
        #expect(words.width >= min(wide * SmallSky.leastScale, side), "\(time) at \(side)")
      }
    }
  }
}

/// The smallest iPhone's small widget keeps the light up beside the times of most evenings.
@Test func theSmallestIPhoneKeepsTheLightBesideAnOrdinaryTime() {
  let lightLeft = 148 - SmallSky.edge - min(17, 148 * 0.103)
  for time in ["11:10 pm", "7:30 am", "7:00 am"] {
    #expect(SmallSky.room(lightLeft: lightLeft, time: SmallSky.width(of: time)) != nil, "\(time)")
  }
  #expect(SmallSky.room(lightLeft: lightLeft, time: SmallSky.width(of: "10:44 pm")) == nil)
}

/// After the lock the moon stands where the light did, and keeps the same ten points from words.
@Test func theSmallOnesMoonIsNeverOnTheWords() {
  var drawn = 0
  for day in 0..<30 {
    let later = Double(day) * 86_400
    let facts = WindowFacts(
      window: .rooftops, now: at(23, 40).addingTimeInterval(later),
      span: Span(
        lock: at(23).addingTimeInterval(later), unlock: at(7).addingTimeInterval(later + 86_400)),
      sky: .toronto, moves: false)
    for words in [[], [Box(x: 18, y: 12, width: 122, height: 110)]] {
      let placement = Placement(
        width: 158, height: 158, style: .widget, words: words, lightMargin: SmallSky.edge)
      let moon = WindowEngine().draw(facts, placement).below.filter { $0.role == .moon }
        .map(\.outline.bounds)
      if words.isEmpty { drawn += moon.isEmpty ? 0 : 1 }
      for disc in moon {
        for box in words {
          let apart =
            disc.x - (box.x + box.width) >= SmallSky.clearOfLight - 0.1
            || disc.y - (box.y + box.height) >= SmallSky.clearOfLight - 0.1
          #expect(apart, "day \(day)")
        }
      }
    }
  }
  // It's still there when nothing is in its way.
  #expect(drawn > 0)
}
