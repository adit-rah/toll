/// With Reduce Motion a page goes, and once it's gone the next one comes. Side by side, each by a clock
/// of its own, they were seen over each other on a phone with little time, one's words on the other's
/// view. So each step waits for the one before, and only one page is ever seen. The next is drawn out of
/// sight before anything goes: drawn only then, it left the screen empty for as long as that took.
public struct Going: Sendable, Equatable {
  public enum Step: Sendable, Equatable {
    /// The page is there, or coming.
    case not
    /// It still stands there whole, and the next one is being drawn out of sight.
    case waits
    /// It fades.
    case fades
    /// Nothing is seen.
    case gone
  }

  public enum Next: Sendable, Equatable {
    /// Let the page fade, and say so once it's gone.
    case fade
    /// Something else has to happen first.
    case wait
    /// The old page can't be seen and the next one is drawn, so that takes its place.
    case come
  }

  public private(set) var step = Step.not
  /// Which fade it is, for whoever says that it's over.
  public private(set) var fade = 0
  /// The page asked for last has been drawn.
  private var isReady = false
  /// Between two pages that have the bar of tabs it stays. Once it goes, it comes with its page.
  private var barStays = true

  public init() {}

  /// How much is seen of the page, all of it at once, and of the bar.
  public var pageShows: Double { step == .not || step == .waits ? 1 : 0 }
  public var barShows: Double { barStays ? 1 : pageShows }

  /// Another page is asked for. Whichever was asked for last comes.
  public mutating func asked(barStays: Bool) {
    if step == .not { step = .waits }
    // Until it has begun to go it's as if the page before had never been asked for.
    self.barStays = barStays && (step == .waits || self.barStays)
    isReady = false
  }

  /// The page asked for last has been drawn. Said twice, only the first counts.
  public mutating func ready() -> Next {
    if isReady || step == .not { return .wait }
    isReady = true
    switch step {
    case .waits:
      (step, fade) = (.fades, fade + 1)
      return .fade
    case .gone: return .come
    case .fades, .not: return .wait
    }
  }

  /// The page has faded. Said by iPhone and by the clock, and an old one never ends the next.
  public mutating func faded(_ fade: Int) -> Next {
    guard step == .fades, fade == self.fade else { return .wait }
    step = .gone
    return isReady ? .come : .wait
  }

  /// The next page stands in its place, unseen still, and now comes. Not if another was asked for.
  public mutating func comes() { if step == .gone, isReady { step = .not } }
}
