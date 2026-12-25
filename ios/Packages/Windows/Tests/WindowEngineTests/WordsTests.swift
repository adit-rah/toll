import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

/// What's really behind a point: the sky, then everything drawn over it that isn't the light, a star
/// or land.
private func behind(_ picture: Picture, _ p: Point) -> Tint {
  var color = Tint.black
  for element in picture.below where [.sky, .words, .glow].contains(element.role) {
    let box = element.outline.bounds
    guard p.x >= box.x, p.x <= box.maxX, p.y >= box.y, p.y <= box.maxY else { continue }
    var share = (p.y - box.y) / box.height
    var opacity = element.opacity
    if case .radial = element.paint {
      share = hypot((p.x - box.midX) / (box.width / 2), (p.y - box.midY) / (box.height / 2))
      if share >= 1 { continue }
    }
    if let fade = element.fadeRight {
      opacity *= 1 - (((p.x - box.x) / box.width - fade) / (1 - fade)).clamped()
    }
    switch element.paint {
    case .solid(let tint): color = color.mixed(tint, opacity)
    case .vertical(let stops), .radial(let stops):
      let i = stops.firstIndex { $0.at >= share } ?? stops.count - 1
      let (a, b) = (stops[max(0, i - 1)], stops[i])
      let t = b.at > a.at ? ((share - a.at) / (b.at - a.at)).clamped() : 1
      let alpha = a.opacity + (b.opacity - a.opacity) * t
      color = color.mixed(a.tint.mixed(b.tint, t), opacity * alpha)
    }
  }
  return color
}

private func ink(_ picture: Picture) -> Tint {
  switch picture.ink {
  case .light: Tint(Tuning.wordsLight)
  case .dark: Tint(Tuning.wordsDark)
  case .locked: Tint(Tuning.wordsLocked)
  }
}

private func worstContrast(_ picture: Picture, _ words: [Box]) -> Double {
  var worst = 21.0
  for box in words {
    for i in 0...3 {
      for j in 0...2 {
        let p = Point(box.x + box.width * Double(i) / 3, box.y + box.height * Double(j) / 2)
        worst = min(worst, ink(picture).contrast(with: behind(picture, p)))
      }
    }
  }
  return worst
}

/// Every day costs too much for every push, so it looks at the days that differ most: the longest,
/// the shortest, a day and night alike, and one at each quarter of the moon. `WINDOW_DAYS=365` looks
/// at every day of a year instead.
private let days: [Night] = {
  if let count = ProcessInfo.processInfo.environment["WINDOW_DAYS"].flatMap(Int.init) {
    let start = Night(year: 2027, month: 1, day: 1)
    return (0..<count).map { start.adding($0, in: Calendar(identifier: .gregorian)) }
  }
  return [(3, 20), (6, 21), (12, 21), (1, 7), (1, 15), (1, 22), (1, 29)].map {
    Night(year: 2027, month: $0.0, day: $0.1)
  }
}()

private let skies = [
  Nights.dry,
  SkyPlace(
    city: "Singapore", latitude: 1.35, longitude: 103.8, timeZone: "Asia/Singapore",
    snowyWinters: false),
  SkyPlace(
    city: "Sydney", latitude: -33.9, longitude: 151.2, timeZone: "Australia/Sydney",
    snowyWinters: false),
]

/// Every 10 minutes of each of those days, with the home screen's words over the sky.
@Test(arguments: Nights.windows, skies)
func wordsCanBeReadAllYear(window: WindowID, sky: SkyPlace) throws {
  let engine = WindowEngine()
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: sky.timeZone))
  var failed: [String] = []
  for night in days {
    let span = try #require(
      night.span(lock: TimeOfDay(23, 10), unlock: TimeOfDay(7, 0), in: calendar))
    for step in 0..<144 {
      let now = span.lock.addingTimeInterval(Double(step - 72) * 600)
      let locked = span.contains(now)
      let words = locked ? Nights.lockedWords : Nights.eveningWords
      let picture = engine.draw(
        Nights.facts(window, now, span: span, sky: sky),
        Placement(width: 390, height: 844, horizon: locked ? 424 : 270, words: words))
      let found = worstContrast(picture, words)
      if found < 4.5 { failed.append("\(now) \(found)") }
    }
  }
  #expect(failed.isEmpty, "\(failed.count), first \(failed.prefix(3))")
}

/// Where the screens put words: under the way out and left of the light, and the list on the land.
private let areas = [
  Box(x: 24, y: 64, width: 232, height: 136), Box(x: 24, y: 520, width: 342, height: 240),
]

/// Every window, every 10 minutes of a winter and a summer day: the engine's answer is enough.
@Test(arguments: Nights.windows)
func theEngineSaysHowWordsCanBeRead(window: WindowID) {
  let engine = WindowEngine()
  for start in [Nights.toronto(23, 12), Nights.toronto(21, 12, month: 6)] {
    let span = Span(
      lock: start.addingTimeInterval(11 * 3600), unlock: start.addingTimeInterval(19 * 3600))
    for step in 0..<144 {
      let now = start.addingTimeInterval(Double(step) * 600)
      let horizon = span.contains(now) ? 424.0 : 270
      for area in areas {
        let place = Placement(
          width: 390, height: 844, horizon: horizon, words: area.y < horizon ? [area] : [])
        let facts = Nights.facts(window, now, span: span)
        let answer = engine.words(area, facts, place)
        #expect(answer.scrim <= 0.5, "too much to hide at \(now): \(answer)")
        #expect(answer.contrast >= 4.5 || answer.scrim > 0)
        #expect(answer.clearTo.map { $0 >= area.maxY } == true || answer.scrim > 0)
      }
    }
  }
}

@Test func wordsOnTheDayLandTakeTheOtherInk() {
  let facts = Nights.facts(.rooftops, Nights.toronto(23, 12), span: nil)
  let place = Placement(width: 390, height: 844, horizon: 270)
  #expect(WindowEngine().words(areas[0], facts, place).ink == .dark)
  #expect(WindowEngine().words(areas[1], facts, place).ink == .light)
}
