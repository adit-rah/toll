import Foundation
import Pages
import Promises

/// Where the taps on one feature lead, when someone comes in by these of its pages and no other.
public struct Doors: Sendable {
  /// Its own pages that were drawn.
  public let shown: Set<PageID>
  /// Every page it asked for, its own or another feature's.
  public let asked: Set<PageID>
  public let sent: [AppCommand]

  /// `statesKept` is how many states of one page are tapped: a wheel has one for every time on it.
  public init<F: Feature>(
    _ feature: F.Type, from pages: [PageID], at now: Snapshot, statesKept: Int
  ) {
    var walked = Walked()
    var walk = FeatureWalk<F>(
      moment: Pages.Moment("doors", now), statesKept: statesKept, returns: true)
    walk.run(&walked, from: pages)
    shown = walked.shown
    asked = walked.opens.union(walked.shown)
    sent = walked.sent
  }
}
