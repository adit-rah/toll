import Foundation

/// The layers that are more marks and light than land.
extension Builder {
  /// Short level marks on open water.
  func ripples(_ layer: WindowSpec.Layer) -> [Element] {
    var dice = Dice(layer.seed ?? 0)
    let color = palette.named((layer.paint?.first ?? "mix(far,sky3,0.35)")[...])
    return (0..<(layer.count ?? 40)).map { _ in
      let near = pow(dice.roll(), 1.6)
      let y = horizon + 3 + (stage.height - horizon) * near
      let width = (10 + 90 * near) * k
      let box = Box(x: dice.between(-20, stage.width), y: y, width: width, height: 0.7 + 1.1 * near)
      return Element(
        .land, .rect(box, corner: 0.6), .solid(color),
        opacity: (layer.opacity ?? 0.2) * (1 - near * 0.6))
    }
  }

  /// Light on water: strokes wider and further apart as they come nearer.
  func shimmer(_ layer: WindowSpec.Layer, x: Step?) -> [Element] {
    var centre = lightX
    if layer.at != nil, case .move(let point)? = x { centre = point.x }
    let top = horizon + (layer.base ?? 0) * k
    let bottom: Double
    if let below = layer.below {
      bottom = horizon + below * k
    } else {
      bottom = horizon + (stage.height - horizon) * 0.8
    }
    let width = layer.size.map { $0 * k } ?? stage.lightWidth
    let color = palette.named((layer.paint?.first ?? "air")[...])
    var strength = layer.opacity ?? 0.62
    strength *= self.strength(layer)
    var dice = Dice(layer.seed ?? 0)
    var out: [Element] = []
    var y = top + 1.5
    while y < bottom {
      let near = (y - top) / (bottom - top)
      let w = width * (0.55 + (layer.spread ?? 2.6) * near) * dice.between(0.45, 1)
      let h = 0.8 + 2.4 * near
      let drift = dice.between(-1, 1) * width * (0.12 + 0.7 * near)
      let box = Box(x: centre + drift - w / 2, y: y, width: w, height: h)
      out.append(
        Element(
          .glow, .rect(box, corner: h / 2), .solid(color),
          opacity: strength * (1 - 0.82 * near) * dice.between(0.55, 1)))
      y += h + 1.2 + 5 * near * dice.between(0.6, 1.3)
    }
    return out
  }

  /// A patch of lit air or land, under the light unless it says where.
  func glow(_ layer: WindowSpec.Layer) -> [Element] {
    let rx = (layer.radius?.first ?? 100) * k
    let ry = (layer.radius?.last ?? 10) * k
    var centre = Point(lightX, horizon)
    if let at = layer.at, let point = text.points(at).first { centre = point }
    centre.y += (layer.base ?? 0) * k
    var strength = layer.opacity ?? 0.22
    if moment.locked { strength = layer.lockedOpacity ?? strength }
    strength *= self.strength(layer)
    let stops: [Stop]
    switch layer.paint.map(palette.paint) ?? .solid(palette.air) {
    case .solid(let tint): stops = [Stop(0, tint, strength), Stop(1, tint, 0)]
    case .vertical(let list), .radial(let list):
      stops = list.map { Stop($0.at, $0.tint, $0.opacity * strength) }
    }
    var element = Element(
      .glow,
      .ellipse(Box(x: centre.x - rx, y: centre.y - ry, width: rx * 2, height: ry * 2)),
      .radial(stops))
    if let top = layer.below {
      element.clip = Box(x: 0, y: horizon + top * k, width: stage.width, height: stage.height)
    }
    return [element]
  }

  /// Many small round things in one shape, four words each: across, along, down and how big.
  func dots(_ layer: WindowSpec.Layer) -> [Step] {
    let words = (layer.d ?? "").split(separator: " ")
    let squash = layer.squash ?? 1
    var steps: [Step] = []
    for i in stride(from: 0, to: words.count - 3, by: 4) {
      let at = "\(words[i]) \(words[i + 1]) \(words[i + 2])"
      guard let c = text.points(at).first, let size = Double(words[i + 3]) else { continue }
      steps += Land.circle(c, rx: size * k, ry: size * k * squash)
    }
    return steps
  }

  /// A few faint stars while it's still evening, in a window high enough to show them then.
  func stars(_ layer: WindowSpec.Layer) -> [Element] {
    guard !moment.locked else { return [] }
    let dark = 1 - moment.daylight
    let count = Double(layer.count ?? 20) * stage.width * horizon / (390 * 270)
    let floor = horizon * (layer.deep ?? 0.6)
    var dice = Dice(layer.seed ?? 0)
    var out: [Element] = []
    for _ in 0..<max(0, Int(count)) {
      let x = dice.between(4, stage.width - 4)
      let y = floor * pow(dice.roll(), 1.15)
      let v = dice.roll()
      if y < stage.starsFrom, x < stage.width * 0.86 { continue }
      let r = 0.5 + 0.75 * v * v * v
      out.append(
        Element(
          .star, .ellipse(Box(x: x - r, y: y - r, width: r * 2, height: r * 2)), .solid(.white),
          opacity: (0.25 + 0.6 * v * v) * dark))
    }
    return out
  }

  /// A world seen from high up: a circle far wider than the window, its top at the horizon.
  func globe(_ layer: WindowSpec.Layer) -> Element {
    let across = (layer.radius?.first ?? 2) * stage.width
    let r = across + (layer.radius?.dropFirst().first ?? 0) * k
    let centre = Point(stage.width / 2, horizon + across)
    var out = element(
      layer, .path(Land.circle(centre, rx: r, ry: r)), role: layer.hides == true ? .land : .glow)
    if case .vertical(let stops) = out.paint { out.paint = .radial(stops) }
    return out
  }
}
