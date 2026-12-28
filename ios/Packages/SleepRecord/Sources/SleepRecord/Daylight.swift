import Foundation

/// Time in daylight as a watch saved it in Health.
public struct DaylightSpell: Sendable, Equatable {
  public let end: Date
  public let minutes: Double

  public init(end: Date, minutes: Double) {
    self.end = end
    self.minutes = minutes
  }
}

public enum Daylight {
  /// When a day's spells added up to long enough to count as having been outside. Nil if they didn't.
  public static func reached(_ spells: [DaylightSpell]) -> Date? {
    var minutes = 0.0
    for spell in spells.sorted(by: { $0.end < $1.end }) {
      minutes += spell.minutes
      if minutes >= Numbers.outsideMinutes { return spell.end }
    }
    return nil
  }
}
