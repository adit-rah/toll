/// Which color the words take, and the least shade behind them that keeps them readable.
enum Words {
  struct Choice {
    var ink: Ink
    /// Drawn over the sky and under the light.
    var shade: [Element]
  }

  /// `sky` and the `light` over it are everything behind the words but the land, which never reaches them.
  /// The shade goes between the two, so what the light puts over it counts.
  static func choose(
    _ sky: [Element], _ light: [Element], moment: Moment, words: [Box], stage: Stage
  ) -> Choice {
    guard !moment.locked else { return Choice(ink: .locked, shade: []) }
    guard let end = words.map(\.maxY).max() else {
      return Choice(ink: moment.daylight >= 0.5 ? .dark : .light, shade: [])
    }
    let points = points(words, over: stage.horizon)
    let behind = Array(zip(points, behind(sky, points)))
    let lights = light.filter { $0.role != .star }.map { (element: $0, box: $0.outline.bounds) }
    func worst(_ ink: Tint, _ over: Tint, _ amount: Double) -> Double {
      behind.map { point, tint in
        ink.contrast(
          with: lights.reduce(tint.mixed(over, amount)) {
            $1.element.over($0, at: point, in: $1.box)
          })
      }.min() ?? 21
    }
    let (pale, dark) = (Tint(Tuning.wordsLight), Tint(Tuning.wordsDark))
    let ink: Ink = worst(pale, .black, 0) >= worst(dark, .black, 0) ? .light : .dark
    let (color, away) = ink == .light ? (pale, Tint.black) : (dark, Tint.white)
    var amount = 0.0
    // A little over the pass mark, so rounding to screen colors can't take it under. Between day and
    // night there are minutes when neither ink reads by itself.
    while amount < 1, worst(color, away, amount) < Tuning.contrast + 0.1 { amount += 0.02 }
    guard amount > 0 else { return Choice(ink: ink, shade: []) }
    let height = end + Tuning.shadeFade
    return Choice(
      ink: ink,
      shade: [
        Element(
          .words, .rect(Box(x: 0, y: 0, width: stage.width, height: height), corner: 0),
          .vertical([
            Stop(0, away, amount), Stop(end / height, away, amount), Stop(1, away, 0),
          ]))
      ])
  }

  static func color(_ ink: Ink) -> Tint {
    switch ink {
    case .light: Tint(Tuning.wordsLight)
    case .dark: Tint(Tuning.wordsDark)
    case .locked: Tint(Tuning.wordsLocked)
    }
  }

  /// Where the words are looked at. Those over land are on the dark ground, which carries light words by
  /// itself.
  static func points(_ words: [Box], over horizon: Double) -> [Point] {
    words.flatMap { box in
      (0...4).map { box.y + box.height * Double($0) / 4 }.filter { $0 < horizon }.flatMap { y in
        [box.x, box.midX, box.maxX].map { Point($0, y) }
      }
    }
  }

  static func behind(_ sky: [Element], _ points: [Point]) -> [Tint] {
    let drawn = sky.filter { $0.role != .star }.map { (element: $0, box: $0.outline.bounds) }
    return points.map { point in
      drawn.reduce(Tint.black) { $1.element.over($0, at: point, in: $1.box) }
    }
  }
}

extension Element {
  /// The color and strength a soft round glow adds at a point.
  func wash(at p: Point, in box: Box) -> (Tint, Double) {
    guard case .radial(let stops) = paint else { return (.black, 0) }
    let dx = (p.x - box.midX) / (box.width / 2)
    let dy = (p.y - box.midY) / (box.height / 2)
    let share = (dx * dx + dy * dy).squareRoot()
    guard share < 1, let i = stops.firstIndex(where: { $0.at >= share }), i > 0 else {
      return share < 1 ? (stops[0].tint, stops[0].opacity * opacity) : (.black, 0)
    }
    let (a, b) = (stops[i - 1], stops[i])
    let t = ((share - a.at) / (b.at - a.at)).clamped()
    return (a.tint.mixed(b.tint, t), (a.opacity + (b.opacity - a.opacity) * t) * opacity)
  }
}
