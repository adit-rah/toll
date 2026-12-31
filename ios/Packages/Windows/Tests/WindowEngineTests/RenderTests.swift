import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

/// Writes pictures to look at, when asked to. See `SVG`.
@Test(.enabled(if: ProcessInfo.processInfo.environment["WINDOWS_SVG_OUT"] != nil))
func writePictures() throws {
  let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["WINDOWS_SVG_OUT"] ?? "")
  try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
  let engine = WindowEngine()
  func write(
    _ name: String, _ facts: WindowFacts, _ placement: Placement
  ) throws {
    let picture = engine.draw(facts, placement)
    try SVG.write(
      picture, at: facts.now.timeIntervalSince1970, width: placement.width,
      height: placement.height
    )
    .write(to: out.appendingPathComponent("\(name).svg"), atomically: true, encoding: .utf8)
  }
  for window in Nights.windows {
    let id = window.rawValue
    for (hour, now) in [
      ("evening", Nights.toronto(23, 20, 15)), ("late", Nights.toronto(23, 22, 45)),
      ("locked", Nights.toronto(24, 0, 10)), ("dawn", Nights.toronto(24, 7, 8)),
      ("day", Nights.toronto(24, 13)),
    ] {
      try write("\(id)-\(hour)", Nights.facts(window, now), Nights.home)
      try write("\(id)-\(hour)-small", Nights.facts(window, now), Nights.smallHome)
    }
    try write(
      "\(id)-page", Nights.facts(window, Nights.toronto(23, 20, 15)),
      Placement(width: 393, height: 852, land: 480, light: .standing(2)))
    try write(
      "widgetL-\(id)", Nights.facts(window, Nights.toronto(23, 23, 40)),
      Placement(
        width: 338, height: 158, style: .widget,
        words: [Box(x: 16, y: 16, width: 156, height: 56)]))
    try write(
      "widgetS-\(id)", Nights.facts(window, Nights.toronto(23, 21, 50)),
      Placement(
        width: 158, height: 158, style: .widget,
        words: [Box(x: 16, y: 16, width: 100, height: 46)]))
    try write(
      "mono-\(id)", Nights.facts(window, Nights.toronto(23, 20, 30)),
      Placement(width: 338, height: 158, style: .oneColor))
    for shape in WindowLook.Shape.allCases {
      let look = WindowLook(window: window, shape: shape, frame: .white)
      let friend = FriendWindow(look: look, hour: .evening, lightIsOn: true)
      let picture = engine.friend(
        friend, now: Nights.toronto(23, 20), sky: .toronto, width: 163, height: 184)
      try SVG.write(
        picture, at: 0, width: 163, height: shape == .round ? 163 : 184
      )
      .write(
        to: out.appendingPathComponent("friend-\(id)-\(shape.rawValue).svg"), atomically: true,
        encoding: .utf8)
    }
  }
}
