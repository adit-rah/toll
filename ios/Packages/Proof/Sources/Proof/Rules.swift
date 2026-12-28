import Foundation

/// What must always hold, whoever built the part. Each rule is written once, here; its name is what a
/// failure prints.
public enum Rule: String, Sendable, CaseIterable {
  /// Apps are locked only inside the hours the lock says it's locking for.
  case lockedPastUnlock = "never-locked-past-the-unlock-time"
  case lockTooLong = "no-lock-over-14-hours"
  /// An unlock has a time it locks again, and a night that locked doesn't come open on its own.
  case unlockedForGood = "never-unlocked-without-a-time-it-locks-again"
  /// Only "I'm up", deleting everything, the 10 seconds to undo a lock by hand, or iPhone taking
  /// access away. A change of time zone isn't one: a lock that's on keeps its real end.
  case endedEarly = "a-lock-that-is-on-is-never-ended-early"
  case endsLater = "a-lock-that-is-on-never-ends-later"
  case twoQuestions = "never-two-questions-in-a-day"
  case tooManyFromTheApp = "at-most-1-notification-a-day-and-1-a-night"
  case tooManyFromFriends = "at-most-3-from-friends-an-evening"
  case soundAfterLock = "nothing-with-a-sound-after-the-lock"
  case newAfterLock = "nothing-new-after-the-lock"
  case sleepTimeWhenOff = "no-sleep-time-for-someone-who-has-them-off"
  case friendAwake = "nothing-says-a-friend-is-awake"
  case sentAtNight = "nothing-sent-to-a-friend-from-midnight-to-5-am"
  case healthOffer = "health-nothing-an-answer-takes-away"
  case soldSaysLock = "nothing-sold-says-lock-unlock-or-block"
}

public struct Violation: Sendable, CustomStringConvertible {
  public let rule: Rule
  public let who: String
  public let at: Date
  public let what: String
  /// Which life or group, and the last things that happened in it before this.
  public var seed: Int? = nil
  public var steps: [String] = []

  public var description: String {
    let line = "\(rule.rawValue): \(who), \(at.ISO8601Format()): \(what)"
    guard let seed else { return line }
    return ([line, "  seed \(seed)"] + steps.map { "    \($0)" }).joined(separator: "\n")
  }
}

/// One list a run adds to, keeping the first fault of each rule so a broken part prints a short page.
struct Faults {
  private(set) var all: [Violation] = []
  private var seen: Set<Rule> = []
  var seed: Int? {
    didSet { steps = [] }
  }
  private var steps: [String] = []

  /// Kept for the next fault to print.
  mutating func step(_ what: String) {
    steps.append(what)
    if steps.count > Numbers.stepsPrinted { steps.removeFirst() }
  }

  mutating func add(_ rule: Rule, _ who: String, _ at: Date, _ what: @autoclosure () -> String) {
    guard seen.insert(rule).inserted else { return }
    all.append(Violation(rule: rule, who: who, at: at, what: what(), seed: seed, steps: steps))
  }
}
