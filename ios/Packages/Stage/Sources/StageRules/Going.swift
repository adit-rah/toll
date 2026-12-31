/// With Reduce Motion a page goes, and once it's gone the next one comes. Side by side, each by a clock
/// of its own, they were seen over each other on a phone with little time, one's words on the other's
/// view. So each step waits for the one before, and there's never more than one page.
public struct Going: Sendable, Equatable {
  public enum Step: Sendable, Equatable {
    /// The page is there, or coming.
    case not
    /// It fades.
    case fades
    /// Nothing is seen, and the next one is being drawn.
    case gone
  }

  public enum Next: Sendable, Equatable {
    /// Let the page fade, and say so once it's gone.
    case fade
    /// The page still fades. Whichever was asked for last comes after it.
    case wait
    /// Nothing is seen now, so the next one takes its place.
    case come
  }

  public private(set) var step = Step.not
  /// Which fade it is, for whoever says that it's over.
  public private(set) var fade = 0
  /// Between two pages that have the bar of tabs it stays. Once it goes, it comes with its page.
  private var barStays = true

  public init() {}

  /// How much is seen of the page, all of it at once, and of the bar.
  public var pageShows: Double { step == .not ? 1 : 0 }
  public var barShows: Double { barStays ? 1 : pageShows }

  /// Another page is asked for.
  public mutating func asked(barStays: Bool) -> Next {
    switch step {
    case .not:
      (step, self.barStays, fade) = (.fades, barStays, fade + 1)
      return .fade
    case .fades:
      self.barStays = self.barStays && barStays
      return .wait
    case .gone: return .come
    }
  }

  /// Said twice, by iPhone and by the clock, and only the first counts. An old one never ends the next.
  public func waits(for fade: Int) -> Bool { step == .fades && fade == self.fade }

  /// The page has faded, and the newest one takes its place, unseen.
  public mutating func came(barStays: Bool) {
    step = .gone
    self.barStays = self.barStays && barStays
  }

  /// The new page has been drawn.
  public mutating func drawn() { if step == .gone { step = .not } }
}
