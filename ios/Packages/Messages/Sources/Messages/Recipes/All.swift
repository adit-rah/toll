import Foundation
import Promises

extension Recipe {
  /// Every message there is. Between two of the same rank the one listed first wins, and for
  /// questions this order is the queue.
  public static let all: [Recipe] =
    faults + lockState + [drivingWarning] + morning + evening + questions + cards
    + notifications + friends

  /// The questions setup leaves for days 2 to 5, with what else may be asked then.
  static let firstDays: Set<String> = [
    "ask-coffee", "ask-wakes", "ask-outside", "ask-saturday", "review-line",
  ]
}
