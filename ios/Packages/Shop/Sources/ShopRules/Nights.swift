import Foundation
import Promises

/// Nights that had a lock, towards a free window. The count never goes back, and a night counts once.
public struct NightCount: Codable, Sendable, Equatable {
  public var count: Int
  /// The newest counted, so none counts twice.
  public var recent: [Night]
  /// Free windows already chosen with these nights.
  public var used: Int

  /// Free windows given back, because what was taken free had been paid for. They only add up, as
  /// `used` does, so that another iPhone's older count can't undo one. Nil in counts saved before.
  public var returned: Int?
  /// The first friend's was one of them.
  public var friendReturned: Bool?

  public init(count: Int = 0, recent: [Night] = [], used: Int = 0) {
    self.count = count
    self.recent = recent
    self.used = used
  }

  public mutating func add(_ past: [PastNight]) {
    for one in past where one.record?.locked == true {
      // A night older than all that are remembered may have been counted already.
      if recent.count >= Numbers.nightsRemembered, let oldest = recent.first, one.night < oldest {
        continue
      }
      guard !recent.contains(one.night) else { continue }
      count += 1
      recent.append(one.night)
      recent.sort()
      recent.removeFirst(max(0, recent.count - Numbers.nightsRemembered))
    }
  }

  /// Another iPhone's count, or an older copy. The larger wins, and a free window that was used
  /// stays used.
  public mutating func merge(_ other: NightCount) {
    count = max(count, other.count)
    used = max(used, other.used)
    if other.returned != nil { returned = max(returned ?? 0, other.returned ?? 0) }
    if other.friendReturned == true { friendReturned = true }
    let both = recent + other.recent.filter { !recent.contains($0) }
    recent = Array(both.sorted().suffix(Numbers.nightsRemembered))
  }

  public var freeToChoose: Int { max(0, count / Numbers.nightsForOne - used + (returned ?? 0)) }
  public var isFreeBack: Bool { freeToChoose > 0 && count / Numbers.nightsForOne <= used }
  public var toNext: Int { Numbers.nightsForOne - count % Numbers.nightsForOne }
}
