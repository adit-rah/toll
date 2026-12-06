import Foundation

/// What the purchase sheet leads with once the free nights are over (D121's proposal, D129): the
/// person's own free nights as their sky, a star a night that was blocked, and the same facts the
/// sheet already counted. Their own nights, with no loss framing and nothing to share. Before the
/// free nights end, or when none of them was blocked, there is no lead and the sheet is as it was.
public struct PurchaseWeek: Equatable, Sendable {
  public var sky: Sky
  /// "6 nights blocked", over the land.
  public var number: String
  /// "You reached for a blocked app 14 times"; nil at none.
  public var reaches: String?
  public var spoken: String

  init?(_ free: FreeNights?, hero: HomeSnapshot.Hero, now: Date, config: TollConfig) {
    guard case .off = hero, let free, free.nightsBlocked > 0 else { return nil }
    sky = Sky(
      nights: free.nightsBlocked, newestIsNew: false, moon: Moon(at: now), light: .evening,
      config: config)
    number = Copy.YourSleep.nights(free.nightsBlocked)
    reaches = free.timesStopped > 0 ? Copy.Morning.putDown(free.timesStopped) : nil
    spoken = [Copy.Purchase.eyebrow, number, reaches].compactMap { $0 }.joined(separator: ". ")
  }
}
