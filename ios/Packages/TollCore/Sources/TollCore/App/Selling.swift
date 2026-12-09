import Foundation

/// When the price may be on screen (D33, D133). Nothing is sold while anything is blocked, and
/// nothing inside the night's lock hours either, even when Dusk is Off and nothing blocks: the
/// night is for sleep, not for a purchase. The way to buy stays; only its price waits.
public enum Selling {
  public static func allowed(_ state: DuskState, now: Date, calendar: Calendar) -> Bool {
    guard !state.isBlocking else { return false }
    return state.lockSleep?.schedule.occurrence(containing: now, calendar: calendar) == nil
  }
}

extension Block {
  /// The block holds apps by its counts, but its selection reads back empty on this phone (D133):
  /// a backup restored to another iPhone, or an iOS that can't read the old encoding. It would
  /// shield nothing and nothing would say so. `read` is what the Screen Time glue decoded; counts
  /// from before they were kept are 0 and never match.
  public func appsLost(read: Int) -> Bool {
    appCount + categoryCount > 0 && read == 0
  }
}
