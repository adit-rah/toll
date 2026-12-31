/// Where the light goes out of sight: the lowest point of the skyline behind it. Below that line,
/// every column the light could be in is covered by land in front of it.
enum Skyline {
  private static let step = 0.5

  static func lowest(_ shapes: [Outline], from: Double, to: Double) -> Double? {
    let edges = shapes.flatMap { $0.edges() }.filter {
      max($0.0.x, $0.1.x) >= from && min($0.0.x, $0.1.x) <= to
    }
    // A column every half point, and one at every corner, where a notch is lowest.
    var columns = Array(stride(from: from, to: to, by: step)) + [to]
    columns += edges.map(\.0.x).filter { $0 > from && $0 < to }
    columns.sort()
    // The top of the land in each column, gathered one edge at a time.
    var tops = [Double](repeating: .infinity, count: columns.count)
    for (a, b) in edges {
      let (left, right) = (min(a.x, b.x), max(a.x, b.x))
      var (low, high) = (0, columns.count)
      while low < high {
        let middle = (low + high) / 2
        if columns[middle] < left { low = middle + 1 } else { high = middle }
      }
      while low < columns.count, columns[low] <= right {
        let y = a.x == b.x ? min(a.y, b.y) : a.y + (b.y - a.y) * (columns[low] - a.x) / (b.x - a.x)
        tops[low] = min(tops[low], y)
        low += 1
      }
    }
    // A column with no land in it never hides the light; the caller's horizon stands for it.
    return tops.contains(.infinity) ? nil : tops.max()
  }

  /// The highest the land stands there.
  static func highest(_ shapes: [Outline], from: Double, to: Double) -> Double? {
    shapes.flatMap { $0.edges() }.compactMap { a, b -> Double? in
      let (left, right) = (max(from, min(a.x, b.x)), min(to, max(a.x, b.x)))
      guard left <= right else { return nil }
      if a.x == b.x { return min(a.y, b.y) }
      let at = { (x: Double) in a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x) }
      return min(at(left), at(right))
    }.min()
  }
}
