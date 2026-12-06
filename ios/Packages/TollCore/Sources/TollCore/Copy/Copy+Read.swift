import Foundation

extension Copy {
  /// Last night against the person's own usual night (D130): a comparison with themselves, said
  /// as fact. "Usual" is theirs; nothing here names a norm or grades the person.
  public enum Read {
    static func title(_ way: SleepTrends.Way) -> String {
      switch way {
      case .toward: "Better than your usual night"
      case .away: "Below your usual night"
      case .steady: "About your usual night"
      }
    }
    static let allNear = "Sleep, falling asleep and waking were all near your usual"

    static func sleep(_ minutes: Double) -> String {
      "\(Trends.shortLength(five(minutes))) \(minutes > 0 ? "more" : "less") sleep"
    }
    static func onset(_ minutes: Double) -> String {
      "asleep \(five(minutes)) min \(minutes < 0 ? "earlier" : "later")"
    }
    static func wake(_ minutes: Double) -> String {
      "woke \(five(minutes)) min \(minutes < 0 ? "earlier" : "later")"
    }
    /// "40 min more sleep · asleep 25 min earlier", the first word capitalized.
    static func joined(_ reasons: [String]) -> String {
      let line = reasons.joined(separator: middleDot)
      return line.prefix(1).uppercased() + line.dropFirst()
    }

    private static func five(_ minutes: Double) -> Int { Int((abs(minutes) / 5).rounded() * 5) }
  }
}
