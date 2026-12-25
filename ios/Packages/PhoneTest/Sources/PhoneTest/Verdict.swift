public struct Verdict: Equatable, Sendable {
  public enum Result: String, Sendable {
    case pass = "pass"
    case fail = "fail"
    case cantTell = "can't tell"
  }

  public var question: Question
  public var result: Result
  /// The counts behind it.
  public var seen: String

  public init(_ question: Question, _ result: Result, _ seen: String) {
    self.question = question
    self.result = result
    self.seen = seen
  }
}
