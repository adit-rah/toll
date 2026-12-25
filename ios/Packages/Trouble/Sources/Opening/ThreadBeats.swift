import Foundation

/// Whether the page's own thread is free. A page can be drawn while that thread never comes free again:
/// it looks right, hears nothing, and iPhone ends the app. So the thread has to answer on time, over and
/// over, before the opening counts as there.
public struct ThreadBeats: Sendable {
  /// How often it's asked, in seconds.
  public static let every: TimeInterval = 0.5
  /// Later than this is a thread that was busy.
  static let mayBeLate: TimeInterval = 0.5

  private var onTime = 0

  public init() {}

  /// It answered `took` seconds after it was asked to in `every`. True once it has been free for
  /// `OpeningWatch.stays` without a gap.
  public mutating func answered(after took: TimeInterval) -> Bool {
    onTime = took <= Self.every + Self.mayBeLate ? onTime + 1 : 0
    return Double(onTime) * Self.every >= OpeningWatch.stays
  }
}
