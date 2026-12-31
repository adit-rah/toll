import Foundation

/// A window's colors at one moment.
struct Palette {
  var sky: [Tint]
  var far: Tint
  var mid: Tint
  var near: Tint
  /// The light: its glow, its face, and the air it warms along the skyline and how strongly.
  var air: Tint
  var face: Tint
  var lowAir: Tint
  var airStrength: Double
  /// The edge of a world seen from high up.
  var rim: Tint
  /// The near land, dark enough for words.
  var ground: Tint
  /// Where the sky's second color is, 0 at the top and 1 at the horizon.
  var second = Tuning.skySecond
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
    rim =
      spec.rim.map { rim in
        Tint.weighted(Time.allCases.map { (Tint(rim[$0.rawValue] ?? ""), moment[$0]) })
      } ?? sky[3]
    // Whatever the sky has of the night, the light has none.
    let open = max(0.0001, 1 - moment[.lock])
    let byNight = moment[.eve] + moment[.late]
    let share = byNight > 0 ? moment[.late] / byNight : 1
    let parts: [(String, Double)] = [
      ("dawn", moment[.dawn] / open), ("day", moment[.day] / open),
      ("eve", byNight / open * max(0, 1 - share / Tuning.free)),
      (
        "free",
        byNight / open
          * (1 - abs(share - Tuning.free) / (share < Tuning.free ? Tuning.free : 1 - Tuning.free))
      ),
      ("late", byNight / open * max(0, (share - Tuning.free) / (1 - Tuning.free))),
    ]
    let known = moment[.lock] < 1 ? parts : [("late", 1)]
    func lamp(_ table: [String: String]) -> Tint {
      Tint.weighted(known.map { (Tint(table[$0.0] ?? ""), $0.1) })
    }
    air = lamp(Tuning.glows)
    face = lamp(Tuning.faces).mixed(Tint(Tuning.lastFace), moment.light.last)
      .mixed(Tint(Tuning.firstFace), moment.light.first)
    lowAir = Tint(Tuning.lowAir).mixed(air, moment[.day] / open)
    airStrength = known.reduce(0) { $0 + (Tuning.airs[$1.0] ?? 0) * $1.1 } * moment.light.air
    ground = near
    snow = sky[2].mixed(.white, moment.locked ? 0.16 : 0.42)
    let words = Tint.weighted(
      Time.allCases.map { (Tint(Tuning.quietWords[$0.rawValue] ?? ""), moment[$0]) })
    let block =
      Tuning.blockShare + (Tuning.blockShareByDay - Tuning.blockShare) * moment.daylight
    let (light, dark) = (Tint(Tuning.wordsLight), Tint(Tuning.groundDark))
    var step = 0.0
    while spec.landIsGround != true, step < 1,
      words.contrast(with: ground.mixed(light, Tuning.barShare).mixed(light, block))
        < Tuning.groundContrast
    {
      step += 0.05
      ground = near.mixed(dark, step)
    }
  }

  /// The sky's color at a height, as the gradient draws it: 0 at the top, 1 at the horizon.
  func skyTint(_ share: Double) -> Tint {
    let stops = skyStops
    let t = share.clamped()
    let i = max(1, stops.firstIndex { $0 >= t } ?? stops.count - 1)
    return sky[i - 1].mixed(sky[i], (t - stops[i - 1]) / (stops[i] - stops[i - 1]))
  }

  var skyStops: [Double] { [0, second, second + (1 - second) * Tuning.skyThird, 1] }

  /// The glow of the hour keeps low, so words that end at this share of the sky can be read on it.
  mutating func keepLow(under share: Double, contrast: Double, daylight: Double) {
    let words = Tint(Tuning.wordsLight)
    while second < Tuning.skySecondLowest, words.contrast(with: skyTint(share)) < contrast {
      second += 0.01
    }
    second -= (second - Tuning.skySecond) * daylight
  }

  static let names: Set = [
    "far", "mid", "near", "sky0", "sky1", "sky2", "sky3", "lit", "air", "rim", "snow", "white",
    "black",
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
    case "rim": return rim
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
