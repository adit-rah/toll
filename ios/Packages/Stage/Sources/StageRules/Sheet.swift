import Pages
import Promises

/// A page as it's drawn, with what it's told apart from another by, and its picture from another.
public struct Sheet: Sendable {
  public enum Place: Sendable {
    case onShow
    /// A finger uncovers it, and it isn't the page on show yet.
    case under
    /// It's the page on show, still on its way in beside the one a finger dragged off it.
    case coming
    /// The one that was dragged off, until it's out of sight.
    case left
    /// With Reduce Motion, the one that stands there until the page on show is drawn, and then goes.
    case goes
  }

  public let page: Page
  public let now: Snapshot
  public let visit: Int
  public let pictures: Int
  public let place: Place
  /// How far down it was when they left it. Nil where the page on show says so itself.
  public let scrolled: Double?

  init(
    _ page: Page, _ now: Snapshot, visit: Int, pictures: Int, _ place: Place,
    scrolled: Double? = nil
  ) {
    (self.page, self.now, self.visit, self.pictures) = (page, now, visit, pictures)
    (self.place, self.scrolled) = (place, scrolled)
  }

  public var isOnShow: Bool { place == .onShow || place == .coming }
  /// It stands one width to the left of the page a finger drags.
  public var isBeside: Bool { place == .under || place == .coming }

  /// How much is seen of it at this share of the way from one page to the next, with Reduce Motion. The
  /// old page is gone after `leaves`, and the next one only comes then. Both go by the one number: each by
  /// a clock of its own, they were seen over each other.
  public func shows(at way: Double, leaves: Double) -> Double {
    switch place {
    case .goes: max(0, 1 - way / leaves)
    // Not none at all, or iPhone might leave it undrawn.
    case .onShow: max(StageNumbers.unseen, (way - leaves) / (1 - leaves))
    case .under, .coming, .left: 1
    }
  }
}

extension Page {
  /// Whether it's a kind of page with a view.
  var showsView: Bool { layout != .list }

  /// Whether this page has the view of another, only higher or lower: the same land, whose colors and sky
  /// may be another moment's. With a light over both and another hour they'd be two. While the light is `moving` it's where the clock has it, whatever each page says.
  func hasTheView(
    of other: Page, _ now: Snapshot, _ later: Snapshot, moving: Bool
  ) -> Bool {
    guard showsView, other.showsView, picture == other.picture else { return false }
    if moving { return true }
    let nights = (LightLevel.of(self, now).isNight, LightLevel.of(other, later).isNight)
    if nights.0 != nights.1 { return false }
    return nights.0 || evening == other.evening || skyLight == .absent || other.skyLight == .absent
  }
}
