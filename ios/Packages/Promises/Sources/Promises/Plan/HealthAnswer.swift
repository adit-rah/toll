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
