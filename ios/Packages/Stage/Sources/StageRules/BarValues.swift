/// Where the numbers over upright bars go. A number may be wider than its bar. It's kept on the page,
/// and the later of two that would touch, or that stand on neighboring bars, goes without.
public enum BarValues {
  /// `widths` is one per bar, nil where there's no number. The answer is each number's middle.
  public static func centers(_ widths: [Double?], across width: Double, gap: Double) -> [Double?] {
    guard !widths.isEmpty else { return [] }
    let step = (width + gap) / Double(widths.count)
    var last: (index: Int, edge: Double)?
    return widths.enumerated().map { index, wide in
      guard let wide else { return nil }
      let over = Double(index) * step + (step - gap) / 2
      let center = min(max(over, wide / 2), max(wide / 2, width - wide / 2))
      if let last, last.index == index - 1 || center - wide / 2 < last.edge + gap { return nil }
      last = (index, center + wide / 2)
      return center
    }
  }
}
