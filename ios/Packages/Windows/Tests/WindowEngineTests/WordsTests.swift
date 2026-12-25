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
    case .linear(let stops), .radial(let stops):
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

/// A year in 10 minute steps, each night taking every third one, with the home screen's words over
/// the sky.
@Test(arguments: Nights.windows)
func wordsCanBeReadAllYear(window: WindowID) throws {
  let engine = WindowEngine()
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: "America/Toronto"))
  var failed: [String] = []
  var night = Night(year: 2027, month: 1, day: 1)
  for day in 0..<365 {
    let span = try #require(
      night.span(lock: TimeOfDay(23, 10), unlock: TimeOfDay(7, 0), in: calendar))
    for step in stride(from: day % 3, to: 144, by: 3) {
      let now = span.lock.addingTimeInterval(Double(step - 72) * 600)
      let locked = span.contains(now)
      let words = locked ? Nights.lockedWords : Nights.eveningWords
      let picture = engine.draw(
        Nights.facts(window, now, span: span),
        Placement(width: 390, height: 844, horizon: locked ? 424 : 270, words: words))
      let found = worstContrast(picture, words)
      if found < 4.5 { failed.append("\(now) \(found)") }
    }
    night = night.adding(1, in: calendar)
  }
  #expect(failed.isEmpty, "\(failed.count), first \(failed.prefix(3))")
}
