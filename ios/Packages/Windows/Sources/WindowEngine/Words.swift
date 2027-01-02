/// Which color the words take, and the least shade behind them that keeps them readable.
enum Words {
  struct Choice {
    var ink: Ink
    /// Drawn over the sky and under the light.
    var shade: [Element]
  }

  /// `sky` is everything behind the words but the land, which never reaches them.
  static func choose(_ sky: [Element], moment: Moment, words: [Box], stage: Stage) -> Choice {
    guard !moment.locked else { return Choice(ink: .locked, shade: []) }
    guard let end = words.map(\.maxY).max() else {
      return Choice(ink: moment.daylight >= 0.5 ? .dark : .light, shade: [])
    }
    let behind = behind(sky, points(words, over: stage.horizon))
    func worst(_ ink: Tint, _ over: Tint, _ amount: Double) -> Double {
      behind.map { ink.contrast(with: $0.mixed(over, amount)) }.min() ?? 21
    }
    let (light, dark) = (Tint(Tuning.wordsLight), Tint(Tuning.wordsDark))
    let ink: Ink = worst(light, .black, 0) >= worst(dark, .black, 0) ? .light : .dark
    let (color, away) = ink == .light ? (light, Tint.black) : (dark, Tint.white)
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
  /// itself. The glow is small beside a long line, so each line is looked at all along.
  static func points(_ words: [Box], over horizon: Double) -> [Point] {
    var points: [Point] = []
    for box in words {
      for row in 0...4 {
        let y = box.y + box.height * Double(row) / 4
        guard y < horizon else { continue }
        points += (0...6).map { (step: Int) in Point(box.x + box.width * Double(step) / 6, y) }
      }
    }
    return points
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
