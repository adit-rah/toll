/// The signs someone may tick, told with `.told(question: "healthSigns", answers:)`: every ticked
/// one, or none. Each telling replaces the last. Any ticked sign makes the answer careful. The fact
/// `fallsAsleepInDay` is true while `sleepyByDay` is ticked, and false once it's unticked.
///
/// The health check before a test is another question, told as "health": `["yes"]`, `["no"]` for
/// "None of these", or `["skip"]`. Neither one answers the other.
public enum HealthSign: String, Codable, Sendable, CaseIterable {
  case gasping, stopsBreathing, restlessLegs, sleepyByDay, snores
}

/// The health question, and the one rule about it. The plan, messages and tests all ask here, so they
/// can't disagree. It comes once, before the first earlier lock, nap or test that would be offered.
public enum HealthAnswer: String, Codable, Sendable {
  case notAsked, clear, careful

  /// From what they tapped on the health check. Only "none of these" is clear: "Skip" counts as yes.
  public init(told answers: [String]) { self = answers == ["no"] ? .clear : .careful }

  /// Whether an earlier lock, a nap or a test may be offered. Before it's asked, the question is what
  /// comes first.
  public var mayOfferEarlierNapOrTest: Bool { self == .clear }
}
