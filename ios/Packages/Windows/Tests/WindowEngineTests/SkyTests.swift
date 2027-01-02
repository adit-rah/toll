import Foundation
import Promises
import Testing

@testable import WindowEngine

/// The same 400 random nights and places every run.
private func randomNights() -> [(Date, SkyPlace, Span)] {
  var dice = Dice(400)
  return (0..<400).map { _ in
    let lock = Date(timeIntervalSince1970: 1_767_225_600 + dice.roll() * 4 * 365 * 86400)
    let place = SkyPlace(
      city: "", latitude: dice.between(-70, 70), longitude: dice.between(-180, 180),
      timeZone: "UTC", snowyWinters: false)
    let span = Span(lock: lock, unlock: lock.addingTimeInterval(dice.between(5, 10) * 3600))
    return (lock.addingTimeInterval(dice.between(0, 5) * 3600), place, span)
  }
}

private let page = Placement(
  width: 393, height: 852, land: 539, home: true, words: Nights.lockedWords)

@Test func starsStayInTheSkyOn400Nights() {
  let engine = WindowEngine()
  for (now, place, span) in randomNights() {
    let picture = engine.draw(Nights.facts(.plainSky, now, span: span, sky: place), page)
    let stars = picture.below.filter { $0.role == .star }
    #expect(stars.count > 20, "an empty sky at \(now)")
    for star in stars {
      let box = star.outline.bounds
      #expect(box.midY < picture.horizon && box.midY >= 0 && box.midX > 0 && box.midX < 393)
      #expect(
        !Nights.lockedWords.contains {
          box.midX > $0.x && box.midX < $0.maxX && box.midY > $0.y && box.midY < $0.maxY
        })
    }
  }
}

@Test func theMoonIsThereOnlyWhenItIsOutside() {
  let engine = WindowEngine()
  var seen = 0
  for (now, place, span) in randomNights() {
    let picture = engine.draw(Nights.facts(.openSea, now, span: span, sky: place), page)
    let moon = picture.below.filter { $0.role == .moon }
    let up = (0...24).contains { step in
      Moon(
        at: span.lock.addingTimeInterval(
          span.unlock.timeIntervalSince(span.lock) * Double(step) / 24),
        latitude: place.latitude, longitude: place.longitude
      ).altitude > 5
    }
    let lit = Moon(at: now, latitude: place.latitude, longitude: place.longitude).lit
    #expect(moon.isEmpty == !(up && lit > 0.01))
    seen += moon.isEmpty ? 0 : 1
    for part in moon {
      let box = part.outline.bounds
      #expect(
        box.midX > 280 && box.maxY < picture.horizon && box.y > 190, "in the words or the sea")
    }
  }
  #expect(seen > 100 && seen < 400)
}

@Test func theWindowLooksSouthFromTheNorthAndNorthFromTheSouth() {
  let stage = Stage(Placement(width: 390, height: 844, horizon: 424), spec: .named(.plainSky))
  let now = Nights.toronto(23, 23, 40)
  let north = NightSky.brightStars(
    stage: stage, clear: 176, latitude: 43.65, longitude: -79.38, date: now)
  let south = NightSky.brightStars(
    stage: stage, clear: 176, latitude: -43.65, longitude: -79.38, date: now)
  // Sirius, the brightest, is in Toronto's south that night.
  #expect(north.contains { $0.radius > 1.59 })
  #expect(north.map(\.x) != south.map(\.x))
}

@Test func rainAndSnowHideTheSky() {
  var spec = WindowSpec.named(.plainSky)
  spec.cloudy = true
  let picture = WindowEngine().draw(
    spec, Nights.facts(.plainSky, Nights.toronto(23, 23, 40)), page)
  #expect(!picture.below.contains { $0.role == .star || $0.role == .moon })
}
