/// Chance that's handed in, so the same nights and the same seed give the same answer.
public struct Dice: RandomNumberGenerator, Sendable {
  private var state: UInt64
  public init(seed: UInt64) { state = seed }

  public mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}

/// Two groups of nights side by side, and how big a difference chance alone would give.
struct Compared: Equatable {
  var difference: Double
  /// Half the width of the range: chance alone stays inside it 19 times in 20.
  var spread: Double
  /// The chance of a difference this big with no link.
  var p: Double
  var with: Int
  var without: Int

  static let nightsOfEach = 10
  private static let shuffles = 999
  private static let enough = 199
  /// Neighbouring nights are alike, so they move together: most of a week, or one weekend.
  private static let blocks = [false: 4, true: 2]

  /// Weeknights and weekends each on their own, put together by how much each has to say. Nil when a
  /// side has too few nights; `short` then says how many more.
  static func of(
    _ nights: [HelpNight], with side: [Bool], using dice: inout Dice
  ) -> [Outcome: Compared]? {
    let strata = [false, true].compactMap { weekend -> Stratum? in
      let at = nights.indices.filter { nights[$0].weekend == weekend }
      let labels = at.map { side[$0] }
      guard labels.contains(true), labels.contains(false) else { return nil }
      return Stratum(
        labels: labels, block: blocks[weekend] ?? 1,
        values: [
          at.map { Double(nights[$0].minutesAsleep) }, at.map { Double(nights[$0].asleepAt) },
        ])
    }
    let with = strata.reduce(0) { $0 + $1.with }
    let without = strata.reduce(0) { $0 + $1.labels.count - $1.with }
    guard with >= nightsOfEach, without >= nightsOfEach else { return nil }
    let seen = differences(strata, strata.map(\.labels))
    var null = [[Double]](repeating: [], count: seen.count)
    var asBig = [Int](repeating: 0, count: seen.count)
    var done = 0
    // Most comparisons show nothing, and that's clear long before the last shuffle.
    while done < shuffles, done < enough || asBig.contains(where: { $0 * 8 < done }) {
      let found = differences(strata, strata.map { $0.redealt(using: &dice) })
      var index = 0
      while index < found.count {
        let size = abs(found[index])
        null[index].append(size)
        if size >= abs(seen[index]) - 1e-9 { asBig[index] += 1 }
        index += 1
      }
      done += 1
    }
    var out: [Outcome: Compared] = [:]
    for (index, outcome) in Outcome.allCases.enumerated() {
      let sorted = null[index].sorted()
      out[outcome] = Compared(
        difference: seen[index], spread: sorted[sorted.count * 95 / 100],
        p: Double(asBig[index] + 1) / Double(done + 1), with: with, without: without)
    }
    return out
  }

  private struct Stratum {
    let labels: [Bool]
    let block: Int
    /// In the order of `Outcome.allCases`.
    let values: [[Double]]
    var with: Int { labels.count { $0 } }

    func redealt(using dice: inout Dice) -> [Bool] {
      // The first cut falls somewhere new each time, so short runs still have many orders.
      let cut = Int(dice.next(upperBound: UInt64(labels.count)))
      let turned = Array(labels[cut...] + labels[..<cut])
      var order = Array(stride(from: 0, to: turned.count, by: block))
      order.shuffle(using: &dice)
      var out = turned
      var to = 0
      for start in order {
        var from = start
        let end = min(start + block, turned.count)
        while from < end {
          out[to] = turned[from]
          from += 1
          to += 1
        }
      }
      return out
    }
  }

  private static func differences(_ strata: [Stratum], _ labels: [[Bool]]) -> [Double] {
    var sums = [Double](repeating: 0, count: Outcome.allCases.count)
    var weight = 0.0
    for (stratum, labels) in zip(strata, labels) {
      let with = Double(stratum.with)
      let without = Double(labels.count) - with
      let share = with * without / (with + without)
      weight += share
      var index = 0
      while index < sums.count {
        var one = 0.0
        var all = 0.0
        stratum.values[index].withUnsafeBufferPointer { values in
          labels.withUnsafeBufferPointer { labels in
            var night = 0
            while night < values.count {
              all += values[night]
              if labels[night] { one += values[night] }
              night += 1
            }
          }
        }
        sums[index] += share * (one / with - (all - one) / without)
        index += 1
      }
    }
    return sums.map { $0 / weight }
  }
}
