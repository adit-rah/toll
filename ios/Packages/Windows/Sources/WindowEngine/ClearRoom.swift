/// Where words and buttons stand, nothing shines: no lit window, star or boat behind them, and the
/// ground under buttons is dark. A page says where they are; every window keeps the place.
enum ClearRoom {
  /// Where the ground behind the buttons starts to be solid. Nil with no buttons.
  static func groundTop(_ buttons: [Box]) -> Double? {
    buttons.map(\.y).min().map { $0 - Tuning.groundAbove }
  }

  /// Where the light's top may be with words and buttons about: under the words it would be
  /// behind, and above the buttons' ground, clear of the ground's fading edge when there's room for
  /// that. Nil when there's no room between, and then there's none.
  static func lightTop(_ wanted: Double, stage: Stage, placement: Placement) -> Double? {
    let half = stage.lightWidth / 2 + Tuning.clearMargin
    let above = placement.words
      .filter { $0.maxX > stage.lightX - half && $0.x < stage.lightX + half }
      .map(\.maxY).max()
    let highest = above.map { $0 + Tuning.clearMargin + 1 } ?? -.infinity
    let lowest = groundTop(placement.buttons).map { $0 - stage.lightHeight - 2 } ?? .infinity
    guard highest <= lowest else { return nil }
    return min(max(wanted, highest), max(lowest - Tuning.groundRise, highest))
  }

  /// A page of the app lays out its own ground, so only a widget, a card or a page with buttons is
  /// touched.
  static func keep(_ picture: Picture, stage: Stage, placement: Placement) -> Picture {
    let boxes = (placement.words + placement.buttons).map { $0.grown(Tuning.clearMargin) }
    guard !boxes.isEmpty, placement.style == .widget || !placement.buttons.isEmpty else {
      return picture
    }
    var picture = picture
    @Sendable func lit(_ element: Element) -> Bool {
      guard element.role == .lamp || element.role == .star || element.role == .living else {
        return false
      }
      let bounds = element.outline.bounds
      return boxes.contains { $0.meets(bounds) }
    }
    picture.below.removeAll(where: lit)
    picture.above.removeAll(where: lit)
    if let living = picture.living {
      // Rain and snow are the air itself. A boat or a train is taken out while it's in the way.
      picture.living = Living(moves: living.moves, still: nil, area: living.area) { seconds in
        living.elements(at: seconds).filter { !($0.isThing && lit($0)) }
      }
    }
    if placement.style != .oneColor, let shade = shade(behind: placement.words, in: picture, stage)
    {
      picture.above.append(shade)
    }
    if let solid = groundTop(placement.buttons), placement.style != .oneColor {
      let start = solid - Tuning.groundRise
      let rest = max(1, stage.height - start)
      picture.above.append(
        Element(
          .ground, .rect(Box(x: 0, y: start, width: stage.width, height: rest), corner: 0),
          .vertical([
            Stop(0, picture.ground, 0), Stop(min(1, Tuning.groundRise / rest), picture.ground),
            Stop(1, picture.ground),
          ])))
    }
    return picture
  }

  /// The words' color was chosen from the sky. Where land or a roof still stands behind them, the
  /// least shade that keeps them readable goes over it. Nil when they can be read as it is.
  private static func shade(behind words: [Box], in picture: Picture, _ stage: Stage) -> Element? {
    guard let end = words.map(\.maxY).max() else { return nil }
    let light = picture.ink != .dark
    let ink = Tint(light ? Tuning.wordsLight : Tuning.wordsDark)
    let away = light ? Tint.black : Tint.white
    let drawn = (picture.below + picture.above).filter { $0.stroke == nil }
    let behind = words.flatMap { box in
      (0...30).flatMap { i in
        (0...6).map { j in
          let p = Point(box.x + box.width * Double(i) / 30, box.y + box.height * Double(j) / 6)
          return drawn.reduce(Tint.black) { $1.over($0, at: p) }
        }
      }
    }
    var amount = 0.0
    while amount < 1,
      behind.contains(where: {
        ink.contrast(with: $0.mixed(away, amount)) < Tuning.contrast + 0.05
      })
    {
      amount += 0.02
    }
    guard amount > 0 else { return nil }
    let height = end + Tuning.shadeFade
    return Element(
      .words, .rect(Box(x: 0, y: 0, width: stage.width, height: height), corner: 0),
      .vertical([
        Stop(0, away, amount), Stop(end / height, away, amount), Stop(1, away, 0),
      ]))
  }
}

extension Element {
  /// Something with a body, and not a drop, a flake or a puff.
  var isThing: Bool {
    let bounds = outline.bounds
    if stroke != nil { return false }
    if case .radial = paint { return false }
    return max(bounds.width, bounds.height) > 4
  }
}

extension Box {
  func grown(_ by: Double) -> Box {
    Box(x: x - by, y: y - by, width: width + by * 2, height: height + by * 2)
  }

  func meets(_ other: Box) -> Bool {
    x < other.maxX && other.x < maxX && y < other.maxY && other.y < maxY
  }
}
