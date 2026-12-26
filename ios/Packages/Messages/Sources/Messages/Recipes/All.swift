import Foundation
import Promises

extension Recipe {
  /// Every message there is. Between two of the same rank the one listed first wins, and for
  /// questions this order is the queue.
  public static let all: [Recipe] =
    faults + [drivingWarning, sleepyByDay] + lockState + testsAndGaps + morning + evening
    + [testReady] + questions + cards + notifications + friends

  /// The questions setup leaves for days 2 to 5, with what else may be asked then.
  static let firstDays: Set<String> = [
    "ask-health", "ask-calendar", "ask-apple-health", "ask-coffee", "ask-wakes", "ask-outside",
    "ask-saturday", "review-line",
  ]
}
