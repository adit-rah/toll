/// Where the light goes out of sight: the lowest point of the skyline behind it. Below that line,
/// every column the light could be in is covered by land in front of it.
enum Skyline {
  static func lowest(_ shapes: [Outline], from: Double, to: Double) -> Double? {
    let edges = shapes.map { $0.edges() }
    var lowest: Double?
    var x = from
    while true {
      var top: Double?
      for shape in edges {
        for (a, b) in shape where min(a.x, b.x) <= x && x <= max(a.x, b.x) {
          let y = a.x == b.x ? min(a.y, b.y) : a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x)
          top = min(top ?? y, y)
        }
      }
      // A column with no land in it never hides the light; the caller's horizon stands for it.
      guard let found = top else { return nil }
      lowest = max(lowest ?? found, found)
      if x >= to { return lowest }
      x = min(to, x + 0.5)
    }
  }
}
