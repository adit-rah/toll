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
    try write(
      "V\(id)", Nights.facts(window, Nights.toronto(23, 20, 30)),
      Placement(width: 390, height: 844, horizon: 270, words: Nights.eveningWords))
    try write(
      "L\(id)", Nights.facts(window, Nights.toronto(23, 23, 40)),
      Placement(width: 390, height: 844, horizon: 424, words: Nights.lockedWords))
    try write(
      "M\(id)", Nights.facts(window, Nights.toronto(23, 8)),
      Placement(width: 390, height: 844, horizon: 321, words: Nights.eveningWords))
    for (size, width, height) in [("se", 375.0, 667.0), ("max", 430.0, 932.0)] {
      try write(
        "V\(id)-\(size)", Nights.facts(window, Nights.toronto(23, 20, 30)),
        Placement(width: width, height: height, horizon: 270, words: Nights.eveningWords))
    }
    for (i, minute) in [0, 4, 8, 9, 10].enumerated() {
      try write(
        "last\(i)-\(id)", Nights.facts(window, Nights.toronto(23, 23, minute)),
        Placement(width: 170, height: 252, style: .widget, horizon: 166))
    }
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
