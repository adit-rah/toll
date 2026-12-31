import Foundation

/// Turns the layers of a window file into shapes.
struct Builder {
  let spec: WindowSpec
  let stage: Stage
  let palette: Palette
  let moment: Moment
  var snowing = false
  var oneColor = false
  var walls: [String: [Land.Wall]] = [:]
  /// The shapes the light goes behind.
  var hiding: [Outline] = []
  /// Where the light is across, and whether there is one.
  var lightX = 0.0
  var lit = false
  /// Where the words in the sky end.
  var wordsEnd: Double?

  var k: Double { stage.scale }
  var horizon: Double { stage.horizon }

  var text: PathText {
    PathText(width: stage.width, horizon: horizon, bottom: stage.height, scale: k)
  }

  static let conditions: Set = [
    "tall", "big", "page", "small", "snow", "unlocked", "lit", "night",
  ]

  func shows(_ layer: WindowSpec.Layer) -> Bool {
    (layer.when ?? []).allSatisfy {
      switch $0 {
      case "tall": stage.tall
      case "big": stage.height >= 250
      case "page": stage.isPage
      case "small": !stage.isPage
      case "snow": snowing
      case "unlocked": !moment.locked
      case "lit": lit
      case "night": moment.daylight < 0.5
      default: false
      }
    }
  }

  func element(_ layer: WindowSpec.Layer, _ outline: Outline, role: Role = .land) -> Element {
    var colors = layer.paint ?? ["near"]
    var opacity = moment.locked ? layer.lockedOpacity ?? layer.opacity ?? 1 : layer.opacity ?? 1
    if moment.daylight >= 0.5, let day = layer.day { colors = day }
    var paint = palette.paint(colors)
    if oneColor {
      paint = .solid(.white)
      opacity = layer.mono ?? 0
    }
    opacity *= strength(layer)
    if let share = layer.goesOut { opacity *= ((lightsOn - share) / 0.01).clamped() }
    var element = Element(
      layer.goesOut == nil ? role : .lamp, pressed(outline, layer), paint, opacity: opacity)
    element.open = layer.open == true
    element.stroke = layer.stroke.map { $0 * k }
    element.replaces = oneColor
    return element
  }

  /// The share of the small lights that are on: most in the evening, none once it's locked.
  var lightsOn: Double {
    if moment.locked { return 0 }
    if moment.last > 0 { return Tuning.lightsLate * pow(1 - moment.last, 1.4) }
    return moment[.eve] * Tuning.lightsInEvening + moment[.late] * Tuning.lightsLate
  }

  /// How strong a layer is at this hour.
  func strength(_ layer: WindowSpec.Layer) -> Double {
    let byHour =
      layer.by.map { by in zip(Time.allCases, by).reduce(0) { $0 + moment[$1.0] * $1.1 } } ?? 1
    return layer.afterDark == true ? byHour * (1 - moment.daylight) : byHour
  }

  /// Lower where a view may not reach as high as this stands. That's the page's doing and never the
  /// hour's.
  private func pressed(_ outline: Outline, _ layer: WindowSpec.Layer) -> Outline {
    guard let fits = layer.fits, let reach = stage.reach else { return outline }
    let size = ((horizon - reach - 14 * k) / (fits * k)).clamped(0.3, 1)
    if size == 1 { return outline }
    return outline.changed { p in
      p.y < horizon ? Point(p.x, horizon - (horizon - p.y) * size) : p
    }
  }

  mutating func elements(_ layer: WindowSpec.Layer) -> [Element] {
    guard shows(layer), !oneColor || layer.mono != nil else { return [] }
    if layer.by != nil, layer.hides != true, strength(layer) <= 0 { return [] }
    var out: [Element]
    switch layer.kind {
    case .shape:
      out = [element(layer, .path(text.steps(layer.d ?? "")))]
    case .roofline: out = roofline(layer)
    case .ridge: out = [element(layer, .path(ridge(layer)))]
    case .windows: out = windows(layer)
    case .ripples: out = ripples(layer)
    case .shimmer: out = shimmer(layer, x: text.steps("M \(layer.at ?? "0 0 0")").first)
    case .glow: out = glow(layer)
    case .dots: out = [element(layer, .path(dots(layer)))]
    case .stars: out = stars(layer)
    case .globe: out = [globe(layer)]
    case .street: return Street(self, layer).elements()
    case .smoke, .drift, .fall: out = []
    }
    if layer.hides == true { hiding += out.filter { $0.stroke == nil }.map(\.outline) }
    if let strength = layer.mirror { out += out.map { mirrored($0, strength) } }
    return out
  }

  private func ridge(_ layer: WindowSpec.Layer) -> [Step] {
    var base = horizon + (layer.base ?? 0) * k
    if let deep = layer.deep { base += deep * (stage.height - horizon) }
    if let through = layer.through {
      return Land.rough(
        text.points(through), amplitude: (layer.amplitude ?? 4) * k, seed: layer.seed ?? 0,
        bottom: horizon)
    }
    return Land.ridge(
      width: stage.width, base: base, amplitude: (layer.amplitude ?? 10) * k,
      seed: layer.seed ?? 0, roughness: layer.roughness ?? 0.5,
      bottom: layer.depth.map { base + $0 * k } ?? stage.height + 4, loops: layer.loops == true)
  }

  private func mirrored(_ element: Element, _ strength: Double) -> Element {
    var copy = element
    let flip = { (p: Point) in Point(p.x, 2 * horizon - p.y) }
    if case .path(let steps) = element.outline {
      copy.outline = .path(
        steps.map {
          switch $0 {
          case .move(let p): .move(flip(p))
          case .line(let p): .line(flip(p))
          case .curve(let a, let b, let p): .curve(flip(a), flip(b), flip(p))
          case .close: .close
          }
        })
    }
    if case .vertical(let stops) = element.paint {
      copy.paint = .vertical(stops.reversed().map { Stop(1 - $0.at, $0.tint, $0.opacity) })
    }
    copy.opacity *= strength
    copy.clip = Box(x: 0, y: horizon, width: stage.width, height: stage.height - horizon)
    return copy
  }

  /// Roofs stay under what stands in the sky, with room to spare.
  private func room(_ base: Double, _ height: Double) -> Double {
    guard let reach = stage.reach else { return height }
    return max(24 * k, min(height, base - reach - 16 * k))
  }

  private mutating func roofline(_ layer: WindowSpec.Layer) -> [Element] {
    let base = horizon + (layer.base ?? 0) * k
    let widths = layer.widths ?? [20, 60]
    let high = room(base, (layer.high ?? 80) * k)
    let made = Land.roofline(
      width: stage.width, base: base, seed: layer.seed ?? 0,
      heights: ((layer.low ?? 10) * k, high),
      widths: ((widths.first ?? 20) * k, (widths.last ?? 60) * k), scale: k * (layer.scale ?? 1),
      pitched: layer.pitched ?? 0.1)
    if let name = layer.name { walls[name] = made.walls }
    var roofs = element(layer, .path(made.steps))
    guard layer.behindLight == true else { return [roofs] }

    // The roofs the light sets and rises behind: plain wide buildings, there at every hour, so it
    // goes down whole.
    let width = stage.lightWidth * 2.9
    let top = horizon - min(spec.evening[1] * k, horizon - base + high) + 1
    let (bottom, step) = (horizon + 30, 9 * k)
    var plain: [Element] = []
    for middle in Set([stage.morning, stage.evening]).sorted() {
      let x = middle - width / 2
      roofs.holes.append(Box(x: x + 1, y: 0, width: width - 2, height: stage.height + 4))
      plain.append(
        element(
          layer,
          .path([
            .move(Point(x, bottom)), .line(Point(x, top)), .line(Point(x + width * 0.78, top)),
            .line(Point(x + width * 0.78, top - step)), .line(Point(x + width * 0.93, top - step)),
            .line(Point(x + width * 0.93, top)), .line(Point(x + width, top)),
            .line(Point(x + width, bottom)), .close,
          ])))
    }
    hiding += plain.map(\.outline)
    return [roofs] + plain
  }

  /// Small lit windows, fewer as it gets later. One goes out at a time, and the last can stay. By
  /// day they're dark panes.
  private func windows(_ layer: WindowSpec.Layer) -> [Element] {
    // One color has room for one thing: the light, and once it's gone, the window left on.
    if oneColor, !moment.locked { return [] }
    let size = (layer.size ?? 4.6) * k
    let gapX = (layer.gaps?.first ?? 8) * k
    let gapY = (layer.gaps?.last ?? 9) * k
    let floor = horizon + (layer.below ?? 26) * k
    var dice = Dice(layer.seed ?? 0)
    var found: [(order: Double, x: Double, y: Double)] = []
    for wall in walls[layer.on ?? ""] ?? [] {
      let across = Int((wall.width - gapX) / (size + gapX))
      if across < 1 { continue }
      let margin = (wall.width - Double(across) * size - Double(across - 1) * gapX) / 2
      for row in 0..<12 {
        let y = wall.top + gapY * 0.9 + Double(row) * (size * 1.5 + gapY)
        if y + size * 1.5 > floor { break }
        for column in 0..<across {
          let order = dice.roll()
          let x = wall.x + margin + Double(column) * (size + gapX)
          if 3 < x, x < stage.width - size - 3 { found.append((order, x, y)) }
        }
      }
    }
    found.sort { ($0.order, $0.x, $0.y) < ($1.order, $1.x, $1.y) }
    var share =
      moment[.eve] * Tuning.lightsInEvening + moment[.late] * Tuning.lightsLate
    if moment.last > 0 { share = Tuning.lightsLate * pow(1 - moment.last, 1.4) }
    if moment.locked { share = 0 }
    share += moment.daylight * Tuning.panesByDay
    let pane = palette.mid.mixed(palette.near, 0.30)
    // In a small picture with no house in front, one of these is the light left on.
    let keep = oneColor || (!stage.tall && !stage.isPage && moment.daylight < 0.5) ? 1.0 : 0.0
    let lit = max(keep, Double(found.count) * share)
    return found.prefix(Int(lit.rounded(.up))).enumerated().map { i, window in
      let tone = Palette.lamp.mixed(Tint("#ffe2b8"), Double(i * 37 % 10) / 10)
        .mixed(pane, moment.daylight)
      var element = Element(
        moment.daylight < 0.5 ? .lamp : .land,
        .rect(Box(x: window.x, y: window.y, width: size, height: size * 1.5), corner: 0),
        .solid(oneColor ? .white : tone),
        opacity: (0.62 + 0.38 * Double(i * 53 % 10) / 10) * min(1, lit - Double(i)))
      element.replaces = oneColor
      return element
    }
  }
}
