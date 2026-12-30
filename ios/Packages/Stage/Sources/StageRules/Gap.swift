import Look

/// What kind of thing a block is, so that space can say what belongs together.
public enum BlockKind: Sendable, Equatable, CaseIterable {
  case title, text, note, heading, list, choices, card, chart, buttons, windows, other
}

extension BlockKind {
  /// The one table of gaps. No screen picks a number.
  public static func gap(_ above: BlockKind, _ below: BlockKind) -> Double {
    if let exact = table.first(where: { $0.0 == above && $0.1 == below }) { return exact.2 }
    if below == .heading { return Metrics.Gap.betweenGroups }
    if below == .buttons { return Metrics.Gap.wordsToWhatTheyIntroduce }
    if [.title, .text, .note].contains(above) { return Metrics.Gap.wordsToWhatTheyIntroduce }
    return 20
  }

  private static let table: [(BlockKind, BlockKind, Double)] = [
    (.title, .text, 12), (.title, .list, 16), (.title, .heading, 28), (.note, .heading, 32),
    (.heading, .heading, 8),
    (.text, .text, 16),
    (.text, .other, 28),
    (.text, .list, 12), (.text, .chart, 16), (.list, .heading, 48), (.card, .heading, 48),
    (.heading, .text, 8), (.heading, .list, 4), (.heading, .card, 16), (.heading, .chart, 16),
    (.heading, .choices, 16), (.heading, .other, 16), (.list, .note, 12), (.list, .text, 48),
    (.list, .windows, 8), (.list, .list, 32), (.list, .chart, 48), (.list, .card, 32),
    (.chart, .list, 48),
    (.chart, .text, 20), (.chart, .note, 20), (.chart, .card, 24), (.chart, .other, 24),
    (.other, .text, 20), (.other, .note, 20), (.other, .other, 24), (.buttons, .other, 40),
    (.buttons, .heading, 48), (.card, .other, 20), (.card, .card, 16), (.card, .text, 20),
    (.card, .note, 20), (.card, .buttons, 24), (.card, .list, 32), (.choices, .choices, 16),
    (.choices, .text, 24), (.choices, .note, 24), (.choices, .other, 24), (.buttons, .text, 16),
    (.buttons, .note, 16), (.buttons, .buttons, 12),
  ]
}
