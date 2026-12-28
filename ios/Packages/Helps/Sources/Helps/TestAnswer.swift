import Promises
import Trials

/// What a test that runs until its answer is clear can say today. The rule and its numbers are
/// `Trials`', which ends the test by them; a 10-day test has no answer.
public enum TestAnswer: Sendable, Equatable {
  /// They fell asleep this many minutes sooner on the days with the change.
  case helped(minutes: Int, low: Int, high: Int)
  /// This many minutes later.
  case later(minutes: Int, low: Int, high: Int)
  /// The whole range is inside the smallest difference that matters. In minutes sooner.
  case noBigDifference(low: Int, high: Int)
  case notYet
  /// It ran as long as a test runs.
  case noClearAnswer

  /// Nil where nothing may be said: a 10-day test, one stopped without an answer, one whose nights
  /// were deleted, and every state in which the app uses no sleep times.
  public static func of(_ trial: Trial, situation: Situation) -> TestAnswer? {
    guard !Quiet.holds(situation), let until = trial.until, !until.withdrawn else { return nil }
    guard let verdict = until.verdict else { return trial.ended == nil ? .notYet : nil }
    return switch verdict.kind {
    case .helped: .helped(minutes: verdict.minutes, low: verdict.low, high: verdict.high)
    case .later: .later(minutes: verdict.minutes, low: verdict.low, high: verdict.high)
    case .noBigDifference: .noBigDifference(low: verdict.low, high: verdict.high)
    case .noClearAnswer: .noClearAnswer
    }
  }
}
