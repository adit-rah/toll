import Foundation
import Promises

/// Nothing has locked for this long before the old plan is offered back. How long is never said.
private let awayNights = 60

extension Snapshot {
  /// The last night apps locked, when that's long ago enough to offer the plan again.
  public var lastLockedLongAgo: Night? {
    let locked = past.last { night in
      switch night.record?.start {
      case .onTime, .early, .firstUse, .late: true
      default: false
      }
    }
    guard usual != nil, let last = locked?.night,
      last.adding(awayNights, in: calendar) <= night
    else { return nil }
    return last
  }
}
