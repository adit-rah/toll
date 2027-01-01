import Foundation
import Promises
import StandIns
import Testing
import WidgetRules

@testable import WindowEngine

/// The time on a widget is read on its sky at every hour and beside every light, also the night the
/// clocks change, right after the lock, and on evenings nothing locks.
private let nights = [
  Night(year: 2026, month: 12, day: 23), Night(year: 2027, month: 3, day: 13),
  Night(year: 2027, month: 6, day: 20), Night(year: 2027, month: 11, day: 6),
]
private let sizes: [(WidgetSize, width: Double, height: Double)] = [
  (.small, 148, 148), (.small, 170, 170), (.wide, 321, 148), (.wide, 364, 170),
  (.large, 321, 324), (.large, 364, 382),
]

private struct Sky {
  let words: Box
  let picture: Picture

  /// Measured first, with the light as it is without words, as the widget does it.
  init(_ time: String, _ size: (WidgetSize, width: Double, height: Double), _ facts: WindowFacts) {
    let small = size.0 == .small
    let place = { (words: [Box]) in
      Placement(
        width: size.width, height: size.height, style: .widget, words: words,
        lightMargin: small ? SmallSky.edge : nil)
    }
    let free = WindowEngine().draw(facts, place([]))
    let compact = size.0 != .large
    let left = free.below.filter { $0.role == .moon || compact && $0.role == .light }
      .map(\.outline.bounds.x).min()
    let wide = SmallSky.width(of: time)
    let room = left.flatMap { left in
      compact
        ? SmallSky.room(lightLeft: left, time: wide)
        : left - SmallSky.edge - 5 >= 90 ? left - SmallSky.edge - 5 : nil
    }
    let words = Box(
      x: SmallSky.edge, y: 34, width: min(wide, room ?? size.width - 2 * SmallSky.edge),
      height: 40)
    var asked = words
    if small { asked.height += SmallSky.clearOfLight - 5 }
    (self.words, picture) = (words, WindowEngine().draw(facts, place([asked])))
  }

  var contrast: Double {
    let behind = Words.behind(picture.below, Words.points([words], over: picture.horizon))
    return behind.map { Words.color(picture.ink).contrast(with: $0) }.min() ?? 21
  }

  var touches: Bool {
    picture.below.filter { $0.role == .moon || $0.role == .light }.map(\.outline.bounds).contains {
      $0.x < words.x + words.width && words.x < $0.x + $0.width
        && $0.y < words.y + words.height && words.y < $0.y + $0.height
    }
  }
}

@Test(arguments: nights.indices, sizes.indices)
func theTimeIsReadOnItsSkyAllNight(night: Int, size: Int) {
  let (night, size) = (nights[night], sizes[size])
  var wrong: Set<String> = []
  for person in [People.losesTrack] {
    let calendar = person.calendar
    let noon = night.date(at: TimeOfDay(12, 0), in: calendar) ?? .distantPast
    let held = day(person, at: noon)
    for half in 0..<50 {
      let now = noon.addingTimeInterval(Double(half) * 1800 + 60)
      for state in [nil, .locked(.init(since: now)), .paused(.chosen, until: nil)]
        as [LockState?]
      {
        let inputs = WidgetInputs(answer: answer(person, at: now, state: state), day: held)
        let card = WidgetRule.card(
          at: now, in: calendar, inputs, messages(person, held), size: size.0)
        guard let time = card.big else { continue }
        for window in [WindowID.rooftops, .openSea, .plainSky] {
          let sky = Sky(
            time, size,
            WindowFacts(window: window, now: now, span: card.sky, sky: .toronto, moves: false))
          let when = calendar.dateComponents([.hour, .minute], from: now)
          let said = "\(window.rawValue) \(when.hour ?? 0):\(when.minute ?? 0) \(card.said)"
          if sky.touches { wrong.insert("touches: \(said)") }
          // The light's glow reaches the last corner of a time it stands under, at 4.1.
          if sky.contrast < 4 { wrong.insert("\(sky.contrast): \(said)") }
        }
      }
    }
  }
  #expect(wrong.isEmpty, "\(wrong.count): \(wrong.sorted().prefix(8))")
}

/// What stands on it in the hour the clocks change is still so when it's read.
@Test(arguments: nights) func theLocksHoursAreTheOnesOnTheClock(night: Night) {
  for person in People.all {
    let noon = night.date(at: TimeOfDay(12, 0), in: person.calendar) ?? .distantPast
    let held = day(person, at: noon)
    for quarter in 0..<96 {
      let now = noon.addingTimeInterval(Double(quarter) * 900)
      let known = answer(person, at: now)
      let card = WidgetRule.card(
        at: now, in: person.calendar, WidgetInputs(answer: known, day: held),
        messages(person, held), size: .lockCircle)
      guard let span = known?.status.span else { continue }
      let clock = { (date: Date) in
        let parts = person.calendar.dateComponents([.hour, .minute], from: date)
        let minute = parts.minute ?? 0
        return "\(((parts.hour ?? 0) + 11) % 12 + 1):\(minute < 10 ? "0" : "")\(minute)"
      }
      switch card.circle {
      case .lockedUntil(let time): #expect(time == clock(span.unlock) && now < span.unlock)
      case .locksAt(let time, let done):
        #expect(time == clock(span.lock) && now < span.lock && (0...1).contains(done))
      default: break
      }
    }
  }
}
