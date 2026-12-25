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
  "id", "version", "engine", "edge", "lightX", "cloudy", "scrim", "sky", "land", "layers",
]
private let commonKeys: Set = ["kind", "name", "when"]
private let paintKeys: Set = [
  "paint", "day", "opacity", "lockedOpacity", "hides", "mono", "mirror",
]

/// The keys each kind of layer reads. Any other is a mistake, such as a misspelled one.
private func keys(of kind: WindowSpec.Layer.Kind) -> Set<String> {
  let own: Set<String> =
    switch kind {
    case .shape: ["d", "stroke"]
    case .roofline: ["seed", "base", "low", "high", "widths", "scale", "pitched", "behindLight"]
    case .ridge: ["seed", "base", "amplitude", "roughness"]
    case .windows: ["on", "seed", "size", "gaps", "below"]
    case .ripples: ["seed", "count"]
    case .shimmer: ["seed", "at", "base", "below", "size"]
    case .glow: ["base", "below", "radius"]
    case .smoke: ["at"]
    case .drift: ["layers", "speed", "rest", "margin"]
    case .fall: ["seed", "count", "size", "speed", "slant", "sway"]
    }
  return own.union(commonKeys).union(paintKeys)
}

private struct SpecCheck {
  var faults: [String] = []
  private var rooflines: Set<String> = []
  private var alive = 0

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
    within(spec.lightX, 0.1...0.9, "lightX")
    within(spec.edge, 0...300, "edge")
    within(spec.scrim, 0...1, "scrim")
    for (name, table, count) in [("sky", spec.sky, 4), ("land", spec.land, 3)] {
      need(Set(table.keys) == Set(times), "\(name) needs exactly \(times)")
      for (time, colors) in table {
        need(colors.count == count, "\(name).\(time) needs \(count) colors")
        for color in colors { need(isHex(color), "\(name).\(time): \(color) isn't #rrggbb") }
      }
    }
    for layer in spec.layers { self.layer(layer, inside: false) }
    need(alive <= 1, "only one layer may move")
  }

  private func isHex(_ text: String) -> Bool {
    text.count == 7 && text.first == "#" && text.dropFirst().allSatisfy(\.isHexDigit)
  }

  private func isColor(_ text: Substring) -> Bool {
    if text.hasPrefix("mix("), text.hasSuffix(")") {
      let parts = Palette.parts(of: text)
      return parts.count == 3 && isColor(parts[0]) && isColor(parts[1])
        && Double(parts[2]).map { (0...1).contains($0) } == true
    }
    return Palette.names.contains(String(text)) || isHex(String(text))
  }

  private mutating func paint(_ list: [String]?, _ name: String) {
    guard let list else { return }
    need(!list.isEmpty, "\(name) is empty")
    for entry in list {
      let words = entry.split(separator: " ")
      switch words.count {
      case 1: need(list.count == 1 && isColor(words[0]), "\(name): \(entry) isn't a color")
      case 2:
        need(
          Double(words[0]).map { (0...1).contains($0) } == true && isColor(words[1]),
          "\(name): \(entry) isn't \"offset color\"")
      default: need(false, "\(name): \(entry) isn't a color")
      }
    }
  }

  private mutating func path(_ text: String, _ name: String) -> [Step] {
    let reader = PathText(width: 390, horizon: 400, bottom: 844, scale: 1)
    guard let steps = reader.read(text), case .move? = steps.first, steps.count > 1 else {
      faults.append("\(name) can't be read to its end: \(text)")
      return []
    }
    return steps
  }

  private mutating func layer(_ layer: WindowSpec.Layer, inside: Bool) {
    let kind = layer.kind.rawValue
    for condition in layer.when ?? [] {
      need(["tall", "snow", "unlocked", "night"].contains(condition), "when: \(condition)?")
    }
    paint(layer.paint, "paint")
    paint(layer.day, "day")
    within(layer.opacity, 0...1, "opacity")
    within(layer.lockedOpacity, 0...1, "lockedOpacity")
    within(layer.mono, 0...1, "mono")
    within(layer.mirror, 0...1, "mirror")
    within(layer.base, -600...600, "\(kind) base")
    need(
      !inside || [.shape, .shimmer].contains(layer.kind), "a drift holds shapes and shimmer only")
    if layer.isAlive { alive += 1 }
    switch layer.kind {
    case .shape:
      within(layer.stroke, 0.1...50, "stroke")
      let steps = path(layer.d ?? "", "d")
      // A filled shape says where it closes, so one cut off part way shows.
      need(layer.stroke != nil || steps.last == .close, "a filled shape ends with Z")
    case .roofline:
      let widths = layer.widths ?? [20, 60]
      need(
        widths.count == 2 && widths[0] >= 8 && widths[0] <= widths[1] && widths[1] <= 400,
        "widths are [narrowest, widest], from 8 to 400: \(widths)")
      need((layer.low ?? 10) <= (layer.high ?? 80), "low is above high")
      within(layer.low, 0...300, "low")
      within(layer.high, 0...300, "high")
      within(layer.scale, 0.1...4, "scale")
      within(layer.pitched, 0...1, "pitched")
      if let name = layer.name { rooflines.insert(name) }
    case .ridge:
      within(layer.amplitude, 0...300, "amplitude")
      within(layer.roughness, 0...1, "roughness")
    case .windows:
      need(rooflines.contains(layer.on ?? ""), "windows go on an earlier roofline's name")
      within(layer.size, 1...40, "size")
      within(layer.below, 0...600, "below")
      let gaps = layer.gaps ?? [8, 9]
      need(gaps.count == 2 && gaps.allSatisfy { (1...100).contains($0) }, "gaps: \(gaps)")
    case .ripples:
      within(layer.count.map(Double.init), 0...1000, "count")
    case .shimmer:
      within(layer.size, 1...200, "size")
      within(layer.below, 0...600, "below")
      if let at = layer.at { _ = path("M \(at) Z", "at") }
    case .glow:
      let radius = layer.radius ?? [100, 10]
      need(radius.count == 2 && radius.allSatisfy { (1...600).contains($0) }, "radius: \(radius)")
      within(layer.below, -600...600, "below")
    case .smoke:
      _ = path("M \(layer.at ?? "") Z", "smoke's at")
    case .drift:
      need(!(layer.layers ?? []).isEmpty, "a drift needs layers")
      within(layer.speed, 0...100, "speed")
      within(layer.rest, 0...1, "rest")
      within(layer.margin, 0...200, "margin")
      for child in layer.layers ?? [] { self.layer(child, inside: true) }
    case .fall:
      within(layer.count.map(Double.init), 0...2000, "count")
      within(layer.size, 1...200, "size")
      within(layer.speed, 1...2000, "speed")
      within(layer.slant, -1...1, "slant")
      within(layer.sway, 0...100, "sway")
    }
  }
}
