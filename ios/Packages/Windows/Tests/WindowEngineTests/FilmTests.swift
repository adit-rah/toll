import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

/// Writes frames of a window to look at, when asked to: WINDOWS_FILM=<folder>, and WINDOWS_FILM_OF, a
/// list of `<window>,<hour>,<minute>,<frames>,<seconds between>`, with spaces between them.
@Test(.enabled(if: ProcessInfo.processInfo.environment["WINDOWS_FILM"] != nil))
func writeFrames() throws {
  let asked = ProcessInfo.processInfo.environment
  let out = URL(fileURLWithPath: asked["WINDOWS_FILM"] ?? "")
  try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
  for film in (asked["WINDOWS_FILM_OF"] ?? "").split(separator: " ") {
    let part = film.split(separator: ",").map(String.init)
    guard part.count == 5, let hour = Int(part[1]), let minute = Int(part[2]),
      let count = Int(part[3]), let step = Double(part[4])
    else { continue }
    let first = Nights.toronto(hour < 7 ? 24 : 23, hour, minute)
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
