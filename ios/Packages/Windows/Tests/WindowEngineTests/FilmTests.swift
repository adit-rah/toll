import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

/// Writes frames of a window to look at, when asked to: WINDOWS_FILM=<folder>, and WINDOWS_FILM_OF, a
/// list of `<window>,<hour>,<minute>,<frames>,<seconds between>`, with spaces between them. A sixth
/// number begins it so many seconds after the next bird comes.
@Test(.enabled(if: ProcessInfo.processInfo.environment["WINDOWS_FILM"] != nil))
func writeFrames() throws {
  let asked = ProcessInfo.processInfo.environment
  let out = URL(fileURLWithPath: asked["WINDOWS_FILM"] ?? "")
  try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
  for film in (asked["WINDOWS_FILM_OF"] ?? "").split(separator: " ") {
    let part = film.split(separator: ",").map(String.init)
    guard part.count >= 5, let hour = Int(part[1]), let minute = Int(part[2]),
      let count = Int(part[3]), let step = Double(part[4])
    else { continue }
    var first = Nights.toronto(hour < 7 ? 24 : 23, hour, minute)
    if part.count == 6, let after = Double(part[5]) {
      let sky = WindowEngine().draw(Nights.facts(WindowID(rawValue: part[0]), first), Nights.home)
      let comes = sky.passing.first?.comes(after: first.timeIntervalSince1970)
      first = comes.map { Date(timeIntervalSince1970: $0 + after) } ?? first
    }
    for frame in 0..<count {
      let now = first.addingTimeInterval(Double(frame) * step)
      let picture = WindowEngine().draw(
        Nights.facts(WindowID(rawValue: part[0]), now), Nights.home)
      let name = "\(part[0])-\(part[1])\(part[2])-\(1000 + frame).svg"
      try SVG.write(picture, at: now.timeIntervalSince1970, width: 393, height: 852)
        .write(to: out.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
  }
}

/// Every moment of a beat, large, for the three birds.
@Test(.enabled(if: ProcessInfo.processInfo.environment["WINDOWS_BIRDS"] != nil))
func writeBirds() throws {
  let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["WINDOWS_BIRDS"] ?? "")
  try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
  var all: [Element] = []
  for (row, bird) in [BirdShape.crow, .gull, .goose].enumerated() {
    for column in 0..<10 {
      for steps in bird.parts(
        turn: Double(column) / 8, strong: column < 8 ? 1 : column == 8 ? 0 : 0.3, size: 50)
      {
        let x = 90 + Double(column) * 150
        let y = 100 + Double(row) * 180
        for (size, down) in [(1.0, 0.0), (0.24, 75)] {
          let bird = Outline.path(steps).scaled(size, about: Point(0, 0)).moved(x: x, y: y + down)
          all.append(Element(.living, bird, .solid(.black)))
        }
      }
    }
  }
  var picture = WindowEngine().draw(Nights.facts(.plainSky, Nights.toronto(24, 13)), Nights.home)
  (picture.below, picture.above, picture.clouds, picture.living) =
    (
      [
        Element(
          .sky, .rect(Box(x: 0, y: 0, width: 1560, height: 560), corner: 0), .solid(Tint("#a3c2de"))
        )
      ], all, [], nil
    )
  try SVG.write(picture, at: 0, width: 1560, height: 560)
    .write(to: out.appendingPathComponent("birds.svg"), atomically: true, encoding: .utf8)
}
