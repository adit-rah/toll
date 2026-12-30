import Look

/// What kind of thing a block is, so that space can say what belongs together.
public enum BlockKind: Sendable, Equatable, CaseIterable {
  case title, text, note, heading, list, choices, card, chart, buttons, windows, other
}

extension BlockKind {
  /// The one table of gaps. No screen picks a number.
  public static func gap(_ above: BlockKind, _ below: BlockKind) -> Double {
    let pairs = table.first { $0.pairs.contains { $0 == (above, below) } }
    if let pairs { return pairs.gap }
    if below == .heading { return Metrics.Gap.betweenGroups }
    if below == .buttons || [.title, .text, .note].contains(above) {
      return Metrics.Gap.wordsToWhatTheyIntroduce
    }
    return Metrics.Space.apart
  }

  /// The pairs that stand closer or further apart than that.
  private static let table: [(gap: Double, pairs: [(BlockKind, BlockKind)])] = [
    (Metrics.Space.tight, [(.heading, .list)]),
    (Metrics.Space.close, [(.heading, .heading), (.heading, .text), (.list, .windows)]),
    (Metrics.Space.near, [(.title, .text), (.text, .list), (.list, .note), (.buttons, .buttons)]),
    (
      Metrics.Space.medium,
      [
        (.title, .list), (.text, .text), (.text, .chart), (.heading, .card), (.heading, .chart),
        (.heading, .choices), (.heading, .other), (.card, .card), (.choices, .choices),
        (.buttons, .text), (.buttons, .note),
      ]
    ),
    (
      Metrics.Space.wide,
      [
        (.chart, .card), (.chart, .other), (.other, .other), (.card, .buttons), (.choices, .text),
        (.choices, .note), (.choices, .other),
      ]
    ),
    (Metrics.Space.clear, [(.title, .heading)]),
    (Metrics.Space.far, [(.note, .heading), (.list, .list), (.list, .card), (.card, .list)]),
    (Metrics.Space.further, [(.buttons, .other)]),
    (Metrics.Space.group, [(.list, .text), (.list, .chart), (.chart, .list)]),
  ]
}
