import Foundation

/// What one layer of a window file needs and allows.
extension SpecCheck {
  private mutating func groups(_ text: String, of size: Int, _ name: String) {
    let words = text.split(separator: " ")
    let numbers = words.allSatisfy { Double($0) != nil || $0 == "b" }
    need(
      !words.isEmpty && words.count.isMultiple(of: size) && numbers,
      "\(name) is numbers, \(size) at a time")
  }

  private mutating func swing(_ swing: Swing?) {
    guard let swing else { return }
    _ = path("M \(swing.about) Z", "a swing's about")
    within(swing.every, 0.5...120, "a swing's every")
    let shares = swing.keys.map { $0.first ?? -1 }
    need(
      swing.keys.count > 1 && swing.keys.allSatisfy { $0.count == 4 } && shares.first == 0
        && shares.last == 1 && shares == shares.sorted(),
      "a swing's keys run from 0 to 1, each [share, right, down, degrees]")
  }

  mutating func layer(_ layer: WindowSpec.Layer, inside parent: WindowSpec.Layer?) {
    let kind = layer.kind.rawValue
    for condition in layer.when ?? [] {
      need(Builder.conditions.contains(condition), "when: \(condition)?")
    }
    paint(layer.paint, "paint")
    paint(layer.day, "day")
    within(layer.opacity, 0...1, "opacity")
    within(layer.lockedOpacity, 0...1, "lockedOpacity")
    need(
      layer.by.map { $0.count == Time.allCases.count && $0.allSatisfy { (0...1).contains($0) } }
        ?? true, "by has a share for each time")
    within(layer.mono, 0...1, "mono")
    within(layer.mirror, 0...1, "mirror")
    within(layer.base, -600...600, "\(kind) base")
    within(layer.fits, 1...900, "fits")
    within(layer.goesOut, 0...1, "goesOut")
    within(layer.deep, 0...1, "deep")
    swing(layer.swing)
    if let parent {
      let held: [WindowSpec.Layer.Kind] = [.shape, .shimmer, .ridge, .dots]
      need(held.contains(layer.kind), "a drift holds shapes, ridges, dots and shimmer only")
      need(layer.glint != true, "a shimmer inside a drift doesn't glint")
      need(layer.hides != true || parent.every != nil, "only land that goes by can hide the light")
    } else {
      need(layer.swing == nil || layer.kind == .drift, "only a moving thing swings")
    }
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
      within(layer.depth, 1...600, "depth")
      if let through = layer.through { groups(through, of: 3, "through") }
    case .windows:
      need(rooflines.contains(layer.on ?? ""), "windows go on an earlier roofline's name")
      within(layer.size, 1...40, "size")
      within(layer.below, 0...600, "below")
      let gaps = layer.gaps ?? [8, 9]
      need(gaps.count == 2 && gaps.allSatisfy { (1...100).contains($0) }, "gaps: \(gaps)")
    case .ripples:
      within(layer.count.map(Double.init), 0...1000, "count")
    case .shimmer:
      within(layer.spread, 0...10, "spread")
      within(layer.size, 1...200, "size")
      within(layer.below, 0...600, "below")
      if let at = layer.at { _ = path("M \(at) Z", "at") }
    case .glow:
      if let at = layer.at { _ = path("M \(at) Z", "at") }
      let radius = layer.radius ?? [100, 10]
      need(radius.count == 2 && radius.allSatisfy { (1...600).contains($0) }, "radius: \(radius)")
      within(layer.below, -600...600, "below")
    case .dots:
      groups(layer.d ?? "", of: 4, "d")
      within(layer.squash, 0.1...4, "squash")
    case .stars:
      within(layer.count.map(Double.init), 0...500, "count")
    case .globe:
      let radius = layer.radius ?? []
      need((1...2).contains(radius.count), "a globe's radius is [widths] or [widths, points more]")
      within(radius.first, 0.6...20, "a globe's radius in widths")
      need(!(layer.paint ?? []).isEmpty, "a globe needs paint")
    case .street:
      for side in [layer.left ?? [], layer.right ?? []] {
        need(
          !side.isEmpty
            && side.allSatisfy {
              $0.count == 4 && $0[0] >= 1 && $0[1] > $0[0] && (1...100).contains($0[2])
            }, "a street's houses are [from, to, how high, gable]")
      }
    case .smoke:
      _ = path("M \(layer.at ?? "") Z", "smoke's at")
    case .drift:
      need(!(layer.layers ?? []).isEmpty, "a drift needs layers")
      within(layer.speed, -100...100, "speed")
      within(layer.every, 0.05...8, "every")
      need(
        layer.arrive.map { $0.count == 2 && (0.05...4).contains($0[1]) } ?? true,
        "arrive is [points lower, how large]")
      if let about = layer.about { _ = path("M \(about) Z", "about") }
      within(layer.rest, 0...1, "rest")
      within(layer.margin, 0...200, "margin")
      for child in layer.layers ?? [] { self.layer(child, inside: layer) }
    case .fall:
      within(layer.count.map(Double.init), 0...2000, "count")
      within(layer.size, 1...200, "size")
      within(layer.speed, 1...2000, "speed")
      within(layer.slant, -1...1, "slant")
      within(layer.sway, 0...100, "sway")
    }
  }
}
