import Foundation

/// Everything that can be wrong with a window file, in words for whoever wrote it. A file with any
/// fault is refused whole: half a window would look like a choice someone made.
extension WindowSpec {
  public static func faults(in data: Data) -> [String] {
    let spec: WindowSpec
    do {
      spec = try JSONDecoder().decode(WindowSpec.self, from: data)
    } catch {
      return ["can't be read: \(error)"]
    }
    var check = SpecCheck()
    check.unknownKeys(data)
    check.window(spec)
    return check.faults
  }
}

private let times = Time.allCases.map(\.rawValue)

private let windowKeys: Set = [
  "id", "version", "engine", "evening", "morning", "line", "reach", "soft", "contrast",
  "landIsGround", "cloudy",
  "rim", "sky",
  "land", "layers", "clouds", "passing",
]
private let commonKeys: Set = ["kind", "name", "when"]
private let paintKeys: Set = [
  "paint", "day", "opacity", "lockedOpacity", "by", "hides", "mono", "mirror", "fits", "goesOut",
  "afterDark", "open", "beyond",
]

/// The keys each kind of layer reads. Any other is a mistake, such as a misspelled one.
private func keys(of kind: WindowSpec.Layer.Kind) -> Set<String> {
  let own: Set<String> =
    switch kind {
    case .shape: ["d", "stroke", "swing"]
    case .roofline: ["seed", "base", "low", "high", "widths", "scale", "pitched", "behindLight"]
    case .ridge:
      ["seed", "base", "amplitude", "roughness", "through", "deep", "depth", "loops", "swing"]
    case .windows: ["on", "seed", "size", "gaps", "below"]
    case .ripples: ["seed", "count"]
    case .shimmer: ["seed", "at", "base", "below", "size", "spread", "glint"]
    case .glow: ["at", "base", "below", "radius"]
    case .dots: ["d", "squash", "swing"]
    case .stars: ["seed", "count", "deep"]
    case .globe: ["radius"]
    case .smoke: ["at"]
    case .drift: ["layers", "speed", "rest", "margin", "every", "arrive", "about", "swing"]
    case .street: ["seed", "left", "right"]
    case .fall: ["seed", "count", "size", "speed", "slant", "sway"]
    }
  return own.union(commonKeys).union(paintKeys)
}

struct SpecCheck {
  var faults: [String] = []
  var rooflines: Set<String> = []
  /// The moving layers go together: nothing still comes between them.
  private var alive = false
  private var past = false

  mutating func need(_ holds: Bool, _ fault: String) {
    if !holds { faults.append(fault) }
  }

  mutating func within(_ value: Double?, _ range: ClosedRange<Double>, _ name: String) {
    guard let value else { return }
    need(range.contains(value), "\(name) is \(value), not \(range)")
  }

  mutating func unknownKeys(_ data: Data) {
    guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
    for key in root.keys where !windowKeys.contains(key) { faults.append("unknown key \(key)") }
    func look(_ layers: [[String: Any]]) {
      for layer in layers {
        guard let kind = (layer["kind"] as? String).flatMap(WindowSpec.Layer.Kind.init) else {
          continue
        }
        for key in layer.keys where !keys(of: kind).contains(key) {
          faults.append("a \(kind.rawValue) has no \(key)")
        }
        look(layer["layers"] as? [[String: Any]] ?? [])
      }
    }
    look(root["layers"] as? [[String: Any]] ?? [])
  }

  mutating func window(_ spec: WindowSpec) {
    need(!spec.id.isEmpty, "id is empty")
    need(spec.version >= 1, "version starts at 1")
    need((1...WindowSpec.engineVersion).contains(spec.engine), "needs engine \(spec.engine)")
    for (name, place) in [("evening", spec.evening), ("morning", spec.morning)] {
      need(
        place.count == 2 && (0.1...0.9).contains(place[0]) && (0...300).contains(place[1]),
        "\(name) is [across, points above the horizon]")
    }
    within(spec.line, 0...400, "line")
    within(spec.reach, 0...400, "reach")
    within(spec.contrast, 4.5...10, "contrast")
    need(
      spec.soft.map { $0.count == 2 && $0.allSatisfy { (0...200).contains($0) } } ?? true,
      "soft is [by night, by day]")
    if let rim = spec.rim {
      need(
        Set(rim.keys) == Set(times) && rim.values.allSatisfy(isHex), "rim needs exactly \(times)")
    }
    for (name, table, count) in [("sky", spec.sky, 4), ("land", spec.land, 3)] {
      need(Set(table.keys) == Set(times), "\(name) needs exactly \(times)")
      for (time, colors) in table {
        need(colors.count == count, "\(name).\(time) needs \(count) colors")
        for color in colors { need(isHex(color), "\(name).\(time): \(color) isn't #rrggbb") }
      }
    }
    sky(spec)
    for layer in spec.layers {
      if layer.isAlive {
        need(!past, "the moving layers go together")
        alive = true
      } else if alive {
        past = true
      }
      self.layer(layer, inside: nil)
    }
  }

  /// What crosses the sky.
  private mutating func sky(_ spec: WindowSpec) {
    let shares = { (by: [Double]) in
      by.count == Time.allCases.count && by.allSatisfy { (0...1).contains($0) }
    }
    if let clouds = spec.clouds {
      need(shares(clouds.by), "clouds' by has a share for each time")
      within(clouds.wind, -20...20, "the wind")
      within(clouds.heavy, 0...1, "heavy")
      need(
        (1...4).contains(clouds.lanes.count)
          && clouds.lanes.allSatisfy {
            $0.count == 3 && (10...400).contains($0[0]) && (40...600).contains($0[1])
              && (0...1).contains($0[2])
          }, "a lane of clouds is [points over the land, how wide, how heaped up]")
      let heights = clouds.lanes.compactMap(\.first)
      need(heights == heights.sorted(), "clouds go from far, which is low, to near")
    }
    for pass in spec.passing ?? [] {
      need(shares(pass.by), "a \(pass.kind.rawValue)'s by has a share for each time")
      within(pass.up, 10...400, "up")
    }
  }

  func isHex(_ text: String) -> Bool {
    text.count == 7 && text.first == "#" && text.dropFirst().allSatisfy(\.isHexDigit)
  }

  func isColor(_ text: Substring) -> Bool {
    if text.hasPrefix("mix("), text.hasSuffix(")") {
      let parts = Palette.parts(of: text)
      return parts.count == 3 && isColor(parts[0]) && isColor(parts[1])
        && Double(parts[2]).map { (0...1).contains($0) } == true
    }
    return Palette.names.contains(String(text)) || isHex(String(text))
  }

  mutating func paint(_ list: [String]?, _ name: String) {
    guard let list else { return }
    need(!list.isEmpty, "\(name) is empty")
    for entry in list {
      let words = entry.split(separator: " ")
      if words.count == 3 {
        need(Double(words[2]).map { (0...1).contains($0) } == true, "\(name): \(entry)'s strength")
      }
      switch words.count {
      case 1: need(list.count == 1 && isColor(words[0]), "\(name): \(entry) isn't a color")
      case 2, 3:
        need(
          Double(words[0]).map { (0...1).contains($0) } == true && isColor(words[1]),
          "\(name): \(entry) isn't \"offset color\"")
      default: need(false, "\(name): \(entry) isn't a color")
      }
    }
  }

  mutating func path(_ text: String, _ name: String) -> [Step] {
    let reader = PathText(width: 390, horizon: 400, bottom: 844, scale: 1)
    guard let steps = reader.read(text), case .move? = steps.first, steps.count > 1 else {
      faults.append("\(name) can't be read to its end: \(text)")
      return []
    }
    return steps
  }
}
