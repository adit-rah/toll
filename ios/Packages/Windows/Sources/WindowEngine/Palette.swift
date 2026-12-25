import Foundation

/// A window's colors at one moment.
struct Palette {
  var sky: [Tint]
  var far: Tint
  var mid: Tint
  var near: Tint
  /// The light: the air around it, and its face.
  var air: Tint
  var face: Tint
  var snow: Tint
  static let lamp = Tint("#f3c48a")

  init(_ spec: WindowSpec, _ moment: Moment) {
    func blend(_ table: [String: [String]], _ index: Int) -> Tint {
      Tint.weighted(
        Time.allCases.map { time in
          (Tint(table[time.rawValue]?[index] ?? ""), moment[time])
        })
    }
    sky = (0..<4).map { blend(spec.sky, $0) }
    far = blend(spec.land, 0)
    mid = blend(spec.land, 1)
    near = blend(spec.land, 2)
    air = Tint("#d6e2ff").mixed(Tint("#fff3d8"), moment.daylight)
    face = Tint("#f3f6ff").mixed(Tint("#fffaf0"), moment.daylight)
    snow = sky[2].mixed(.white, moment.locked ? 0.16 : 0.42)
  }

  /// The sky's color at a height, as the gradient draws it: 0 at the top, 1 at the horizon.
  func skyTint(_ share: Double) -> Tint {
    let stops = Palette.skyStops
    let t = share.clamped()
    let i = max(1, stops.firstIndex { $0 >= t } ?? stops.count - 1)
    return sky[i - 1].mixed(sky[i], (t - stops[i - 1]) / (stops[i] - stops[i - 1]))
  }

  static let skyStops = [0, 0.42, 0.78, 1]

  static let names: Set = [
    "far", "mid", "near", "sky0", "sky1", "sky2", "sky3", "lit", "air", "snow", "white", "black",
  ]

  /// What's between the commas of a "mix(…)", leaving inner mixes whole.
  static func parts(of mix: Substring) -> [Substring] {
    let inner = mix.dropFirst(4).dropLast()
    var parts: [Substring] = []
    var depth = 0
    var start = inner.startIndex
    for i in inner.indices {
      if inner[i] == "(" { depth += 1 }
      if inner[i] == ")" { depth -= 1 }
      if inner[i] == ",", depth == 0 {
        parts.append(inner[start..<i])
        start = inner.index(after: i)
      }
    }
    parts.append(inner[start...])
    return parts
  }

  /// "near", "#000000", or "mix(near,sky3,0.4)".
  func named(_ text: Substring) -> Tint {
    if text.hasPrefix("mix("), text.hasSuffix(")") {
      let parts = Palette.parts(of: text)
      guard parts.count == 3 else { return .black }
      return named(parts[0]).mixed(named(parts[1]), Double(parts[2]) ?? 0)
    }
    switch text {
    case "far": return far
    case "mid": return mid
    case "near": return near
    case "sky0": return sky[0]
    case "sky1": return sky[1]
    case "sky2": return sky[2]
    case "sky3": return sky[3]
    case "lit": return Palette.lamp
    case "air": return air
    case "snow": return snow
    case "white": return .white
    case "black": return .black
    default: return Tint(String(text))
    }
  }

  /// One color, or "offset color" pairs from top to bottom.
  func paint(_ list: [String]) -> Paint {
    if list.count == 1, !list[0].contains(" ") { return .solid(named(list[0][...])) }
    return .vertical(
      list.map { entry in
        let words = entry.split(separator: " ")
        let color = words.count > 1 ? words[1] : words.first ?? "black"
        let strength = words.count > 2 ? Double(words[2]) ?? 1 : 1
        return Stop(Double(words.first ?? "0") ?? 0, named(color), strength)
      })
  }
}
