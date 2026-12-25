/// The rows of the health question, as the ids its answer is told with:
/// `.told(question: "health", answers:)` carries the ticked ones, `["no"]` for "None of these", or
/// `["skip"]`. That's the only way in. The plan then gives `healthAnswer()`, and the fact
/// `fallsAsleepInDay` when `sleepyByDay` was ticked.
public enum HealthSign: String, Codable, Sendable, CaseIterable {
  case gasping, stopsBreathing, restlessLegs, sleepyByDay, snores
}

/// The health question, and the one rule about it. The plan, messages and tests all ask here, so they
/// can't disagree. It comes once, before the first earlier lock, nap or test that would be offered.
public enum HealthAnswer: String, Codable, Sendable {
  case notAsked, clear, careful

  /// From what they tapped. Only "none of these" is clear: "Skip" counts as yes.
  public init(told answers: [String]) { self = answers == ["no"] ? .clear : .careful }

  /// Whether an earlier lock, a nap or a test may be offered. Before it's asked, the question is what
  /// comes first.
  public var mayOfferEarlierNapOrTest: Bool { self == .clear }
}
