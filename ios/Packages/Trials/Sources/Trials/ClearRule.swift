import Foundation

/// When a test that runs until its answer is clear may speak, and what it says. Rules only: the same
/// nights give the same answer.
public enum ClearRule {
  public struct Sample: Sendable, Equatable {
    /// Which day of the test, from 0.
    public var day: Int
    public var on: Bool
    /// Friday's and Saturday's nights.
    public var weekend: Bool
    /// When they fell asleep, in minutes after noon.
    public var asleep: Double

    public init(day: Int, on: Bool, weekend: Bool, asleep: Double) {
      self.day = day
      self.on = on
      self.weekend = weekend
      self.asleep = asleep
    }
  }

  /// Positive is sooner on the days with the change.
  public struct Difference: Sendable, Equatable {
    public var minutes: Double
    public var error: Double
  }

  /// The difference after this many days. Nil while there are too few nights of either kind of day,
  /// or of weekdays or weekends.
  public static func difference(_ samples: [Sample], days: Int) -> Difference? {
    let nights = samples.filter { $0.day >= 0 && $0.day < days }
    let on = nights.count { $0.on }
    let weekend = nights.count { $0.weekend }
    guard days > 1, min(on, nights.count - on) >= Numbers.clearNightsOfEach,
      min(weekend, nights.count - weekend) >= Numbers.clearNightsOfWeek
    else { return nil }
    var values = nights.map(\.asleep)
    for side in [false, true] {
      let middle = median(nights.filter { $0.weekend == side }.map(\.asleep))
      for index in nights.indices where nights[index].weekend == side { values[index] -= middle }
    }
    // Odd nights are pulled in, so that one can't carry the answer.
    let off = values.map { abs($0) }
    var usual = Numbers.robust * median(off)
    if usual == 0 { usual = Numbers.robustOfMean * off.reduce(0, +) / Double(off.count) }
    let edge = Numbers.oddNight * usual
    values = values.map { min(max($0, -edge), edge) }
    let rows = nights.map { night in
      [1, night.on ? 1 : 0, night.weekend ? 1 : 0, -1 + 2 * Double(night.day) / Double(days - 1)]
    }
    var square = [[Double]](repeating: [Double](repeating: 0, count: 4), count: 4)
    var right = [Double](repeating: 0, count: 4)
    for (row, value) in zip(rows, values) {
      for i in 0..<4 {
        right[i] += row[i] * value
        for j in 0..<4 { square[i][j] += row[i] * row[j] }
      }
    }
    for i in 0..<4 { square[i][i] += 1e-6 }
    let inverse = inverted(square)
    let fit = inverse.map { line in zip(line, right).reduce(0) { $0 + $1.0 * $1.1 } }
    var left = 0.0
    for (row, value) in zip(rows, values) {
      let miss = value - zip(row, fit).reduce(0) { $0 + $1.0 * $1.1 }
      left += miss * miss
    }
    let spread = left / Double(max(nights.count - 6, 1))
    return Difference(minutes: -fit[1], error: max(spread * inverse[1][1], 1e-9).squareRoot())
  }

  /// Whether so many more nights are missing on one kind of day that the ones left can't be
  /// compared. `changed` of the days have the change.
  static func missesUnlike(_ samples: [Sample], days: Int, changed: Int) -> Bool {
    let known = samples.filter { $0.day >= 0 && $0.day < days }
    let on = known.count { $0.on }
    let ordinary = days - changed
    guard changed > 0, ordinary > 0 else { return false }
    let shared = Double(days - known.count) / Double(days)
    let error = (shared * (1 - shared) * (1 / Double(changed) + 1 / Double(ordinary))).squareRoot()
    let apart =
      Double(changed - on) / Double(changed)
      - Double(ordinary - (known.count - on)) / Double(ordinary)
    return error > 0 && abs(apart) / error > Numbers.unlikeMissing
  }

  /// What a look says. Nil for "go on".
  public static func look(_ samples: [Sample], days: Int, on changed: Int) -> Verdict? {
    guard let found = difference(samples, days: days),
      !missesUnlike(samples, days: days, changed: changed)
    else { return nil }
    let (size, reach) = (abs(found.minutes), Numbers.clearErrors * found.error)
    func whole(_ value: Double) -> Int { Int(value.rounded()) }
    func verdict(_ kind: Verdict.Kind, _ minutes: Double) -> Verdict {
      Verdict(
        kind, days: days, minutes: whole(minutes), low: whole(minutes - reach),
        high: whole(minutes + reach))
    }
    if found.minutes / found.error > Numbers.clearErrors { return verdict(.helped, size) }
    if -found.minutes / found.error > Numbers.clearErrors { return verdict(.later, size) }
    if size + reach < Numbers.bigDifference { return verdict(.noBigDifference, found.minutes) }
    return nil
  }

  private static func median(_ values: [Double]) -> Double {
    let sorted = values.sorted()
    guard !sorted.isEmpty else { return 0 }
    return (sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]) / 2
  }

  /// Gauss and Jordan. The little added to the diagonal means there's always a way through.
  private static func inverted(_ matrix: [[Double]]) -> [[Double]] {
    let size = matrix.count
    var rows = matrix.indices.map { i in matrix[i] + (0..<size).map { $0 == i ? 1.0 : 0 } }
    for column in 0..<size {
      var best = column
      for row in column..<size where abs(rows[row][column]) > abs(rows[best][column]) { best = row }
      rows.swapAt(column, best)
      let by = rows[column][column]
      rows[column] = rows[column].map { $0 / by }
      for row in 0..<size where row != column {
        let times = rows[row][column]
        rows[row] = zip(rows[row], rows[column]).map { $0 - times * $1 }
      }
    }
    return rows.map { Array($0[size...]) }
  }
}
