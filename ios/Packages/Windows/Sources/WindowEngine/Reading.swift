extension Element {
  /// The color at a point once this is painted over `under`.
  func over(_ under: Tint, at p: Point) -> Tint {
    over(under, at: p, in: outline.bounds)
  }

  func over(_ under: Tint, at p: Point, in box: Box) -> Tint {
    guard p.x >= box.x, p.x <= box.maxX, p.y >= box.y, p.y <= box.maxY, box.width > 0,
      box.height > 0
    else { return under }
    if holes.contains(where: { p.x >= $0.x && p.x <= $0.maxX && p.y >= $0.y && p.y <= $0.maxY }) {
      return under
    }
    if let clip, !(p.x >= clip.x && p.x <= clip.maxX && p.y >= clip.y && p.y <= clip.maxY) {
      return under
    }
    if case .radial = paint {
      let (tint, alpha) = wash(at: p, in: box)
      return under.mixed(tint, alpha)
    }
    var winding = 0
    for (a, b) in outline.edges() where (a.y <= p.y) != (b.y <= p.y) {
      if a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x) > p.x { winding += b.y > a.y ? 1 : -1 }
    }
    guard winding != 0 else { return under }
    switch paint {
    case .solid(let tint): return under.mixed(tint, opacity)
    case .radial: return under
    case .vertical(let stops):
      let share = (p.y - box.y) / box.height
      let i = stops.firstIndex { $0.at >= share } ?? stops.count - 1
      let (a, b) = (stops[max(0, i - 1)], stops[i])
      let t = b.at > a.at ? ((share - a.at) / (b.at - a.at)).clamped() : 1
      return under.mixed(
        a.tint.mixed(b.tint, t), opacity * (a.opacity + (b.opacity - a.opacity) * t))
    }
  }
}
