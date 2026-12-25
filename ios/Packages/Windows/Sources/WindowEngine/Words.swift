/// Which color the words take, and the least shade behind them that keeps them readable.
enum Words {
  struct Choice {
    var ink: Ink
    /// Drawn over the sky and under the light.
    var shade: [Element]
  }

  static func choose(
    stage: Stage, spec: WindowSpec, palette: Palette, moment: Moment, words: [Box], screen: Bool,
    glow: Element?
  ) -> Choice {
    let light = Tint(Tuning.wordsLight)
    let dark = Tint(Tuning.wordsDark)
    var shade: [Element] = []
    guard !words.isEmpty else {
      let ink: Ink = moment.locked ? .locked : moment.daylight >= 0.5 ? .dark : .light
      return Choice(ink: ink, shade: [])
    }
    // Words over land are on the dark ground, which carries light words by itself.
    let end = (words.map(\.maxY).max() ?? 0) + 50
    let designed =
      screen && stage.height >= 600 ? (spec.scrim ?? 0) * moment[.eve] : 0
    let width = stage.lightX - stage.lightWidth / 2 - 14
    if designed > 0.01 {
      var element = Element(
        .words, .rect(Box(x: 0, y: 0, width: width, height: end), corner: 0),
        .vertical([
          Stop(0, palette.sky[0], designed), Stop(0.7, palette.sky[0], designed * 0.91),
          Stop(1, palette.sky[0], 0),
        ]))
      element.fadeRight = 0.6
      shade.append(element)
    }

    // What's really behind the words: the sky and the window's own shade, with the light's glow
    // over both where it reaches.
    var behind: [(sky: Tint, glow: (Tint, Double))] = []
    for box in words {
      for i in 0...4 {
        let y = box.y + box.height * Double(i) / 4
        if y >= stage.horizon { continue }
        let sky = palette.skyTint(y / (stage.horizon + 2))
        for x in [box.x, box.midX, box.maxX] {
          let fade = ((width - x) / (width * 0.4)).clamped()
          let under = sky.mixed(palette.sky[0], designed * fade * (1 - 0.09 * y / end))
          behind.append((under, glow?.wash(at: Point(x, y)) ?? (.black, 0)))
        }
      }
    }

    func worst(_ ink: Tint, _ over: Tint, _ amount: Double) -> Double {
      behind.map { ink.contrast(with: $0.sky.mixed(over, amount).mixed($0.glow.0, $0.glow.1)) }
        .min() ?? 21
    }
    if moment.locked {
      return Choice(ink: .locked, shade: shade)
    }
    let ink: Ink = worst(light, .black, 0) >= worst(dark, .black, 0) ? .light : .dark
    let (color, away) = ink == .light ? (light, Tint.black) : (dark, Tint.white)
    var amount = 0.0
    // A little over the pass mark, so rounding to screen colors can't take it under.
    while amount < 1, worst(color, away, amount) < Tuning.contrast + 0.1 { amount += 0.02 }
    if amount > 0 {
      shade.append(
        Element(
          .words, .rect(Box(x: 0, y: 0, width: stage.width, height: end + 40), corner: 0),
          .vertical([
            Stop(0, away, amount), Stop(end / (end + 40), away, amount), Stop(1, away, 0),
          ])))
    }
    return Choice(ink: ink, shade: shade)
  }
}

extension Element {
  /// The color and strength a soft round glow adds at a point.
  func wash(at p: Point) -> (Tint, Double) {
    guard case .radial(let stops) = paint else { return (.black, 0) }
    let box = outline.bounds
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
