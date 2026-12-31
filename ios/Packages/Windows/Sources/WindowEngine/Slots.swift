/// Closes the thin slots of sky that can open between two shapes of land. Roofs are made from a
/// seed, so at some width two of them stop a point or two apart, which shows as a bright line.
enum Slots {
  private static let step = 0.25

  static func fill(
    _ behind: inout [Element], _ front: inout [Element], hiding: inout [Outline], width: Double,
    floor: Double
  ) {
    let all = behind + front
    let split = behind.count
    let solid = all.indices.filter { i in
      let e = all[i]
      return e.role == .land && !e.open && e.stroke == nil && e.clip == nil
        && (e.opacity >= 1 || e.replaces)
    }
    let count = Int(width / step) + 1
    // How high the land stands in each thin column, in points above the floor.
    var heights = [Double](repeating: 0, count: count)
    for i in solid {
      let element = all[i]
      for (a, b) in element.outline.edges() where a.x != b.x {
        let first = max(0, Int((min(a.x, b.x) / step).rounded(.up)))
        let last = min(count - 1, Int((max(a.x, b.x) / step).rounded(.down)))
        for column in stride(from: first, through: last, by: 1) {
          let x = Double(column) * step
          if element.holes.contains(where: { x >= $0.x && x <= $0.maxX }) { continue }
          let y = a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x)
          heights[column] = max(heights[column], floor - y)
        }
      }
    }

    // Any valley narrower than the least slot comes up to the lower of its two sides.
    let reach = Int(Tuning.leastSlot / step / 2)
    func spread(_ values: [Double], _ better: (Double, Double) -> Bool) -> [Double] {
      var out = values
      for i in values.indices {
        var j = max(0, i - reach)
        let end = min(values.count - 1, i + reach)
        var best = values[j]
        while j < end {
          j += 1
          if better(values[j], best) { best = values[j] }
        }
        out[i] = best
      }
      return out
    }
    let closed = spread(spread(heights, >), <)

    var fills: [(after: Int, element: Element)] = []
    var column = 0
    while column < count {
      guard closed[column] - heights[column] > 0.5 else {
        column += 1
        continue
      }
      let start = column
      var deepest = 0.0
      var level = closed[column]
      while column < count, closed[column] - heights[column] > 0.5 {
        deepest = max(deepest, closed[column] - heights[column])
        level = min(level, closed[column])
        column += 1
      }
      guard deepest >= Tuning.slotDepth else { continue }
      let box = Box(
        x: Double(start) * step - step * 2, y: floor - level,
        width: Double(column - start) * step + step * 3, height: level + 1)
      // It takes the color of the frontmost land beside it.
      let beside = [Point(box.x - 0.5, box.y + 0.5), Point(box.maxX + 0.5, box.y + 0.5)]
      for i in solid.reversed() {
        guard let p = beside.first(where: { all[i].over(.black, at: $0) != .black }) else {
          continue
        }
        var element = all[i]
        element.outline = .path([
          .move(Point(box.x, box.maxY)), .line(Point(box.x, box.y)), .line(Point(box.maxX, box.y)),
          .line(Point(box.maxX, box.maxY)), .close,
        ])
        element.holes = []
        if !element.replaces { element.paint = .solid(all[i].over(.black, at: p)) }
        fills.append((i, element))
        hiding.append(element.outline)
        break
      }
    }

    // From the end, so earlier places don't shift.
    for fill in fills.sorted(by: { $0.after > $1.after }) {
      if fill.after < split {
        behind.insert(fill.element, at: fill.after + 1)
      } else {
        front.insert(fill.element, at: fill.after - split + 1)
      }
    }
  }
}
