import Pages
import Promises

/// How a page leaves for the next, which comes by the same movement.
public struct Leaving: Sendable, Equatable {
  public var motion: Motion
  public var back: Bool
  /// The page that comes has a view.
  public var toView: Bool

  public init(_ motion: Motion, back: Bool, toView: Bool = false) {
    self.motion = motion
    self.back = back
    self.toView = toView
  }
}

/// The page that's drawn, and nothing else is. Where someone is (`Journey`) changes with their tap, and
/// this comes after it: at once on a page that stays, and in two steps to another one. The page on show
/// is drawn once more first, with the movement it leaves by. Without that it kept the movement it had
/// come by, and slid off under words that were fading in.
public struct Shown: Sendable {
  public private(set) var page: Page?
  /// How things stood when it was drawn.
  public private(set) var now: Snapshot
  public private(set) var leaving: Leaving
  /// Counts the turns that were asked for, and the pages that have come.
  public private(set) var asked = 0
  public private(set) var visit = 0
  /// Counts the pictures that gave way to another, height and ground with it.
  public private(set) var pictures = 0
  private var next: (page: Page?, now: Snapshot)?

  public init(_ page: Page?, _ now: Snapshot, leaving: Leaving) {
    (self.page, self.now, self.leaving) = (page, now, leaving)
  }

  /// The newest page there is: the one that's about to come, or else the one that's drawn.
  public var newest: (page: Page?, now: Snapshot) { next ?? (page, now) }

  /// What an input is about. A finger means the page it sees, and an answer may come for one that's
  /// still on its way.
  public func read(by input: PageInput) -> Snapshot {
    input.isTouch ? now : newest.now
  }

  /// The page as it is by now. While another is about to come, it's that one: drawn at once it would
  /// take the old one's place with no movement.
  public mutating func draw(_ page: Page?, _ now: Snapshot) {
    guard next == nil else {
      next = (page, now)
      return
    }
    let wordsGo =
      if let page, let before = self.page { Movement.rearranges(before, page) } else { true }
    show(page, now, wordsGo: wordsGo)
  }

  /// Another page is to come. Asked again before it has, the last one does.
  public mutating func turn(to page: Page?, _ now: Snapshot, leaving: Leaving) {
    (next, self.leaving) = ((page, now), leaving)
    asked += 1
  }

  /// It comes, now that the page on show has been drawn as it leaves. False when it has already. While
  /// the light is `moving`, the view goes on from one page to the next, and only its height changes.
  public mutating func arrive(moving: Bool = false) -> Bool {
    guard let next else { return false }
    self.next = nil
    // The land of a page with a view is as high as its words, so the view goes with them.
    let goesOn = moving && page?.layout == .view
    let fades = leaving.motion.shape == .fade || next.page?.layout == .view && !goesOn
    show(next.page, next.now, wordsGo: true, fades: fades)
    visit += 1
    return true
  }

  /// One picture stays in sight for as long as it shows the same. Another hour or another window goes
  /// with the words that go: the sky went from day to night in one frame, under words made for the day.
  /// Where the words stay, it changes in its place, at once, as their color does. A page that goes by a
  /// fade takes its picture along, whatever it shows: with Reduce Motion the lock turned an evening to
  /// night in one frame, since nothing sinks there.
  private mutating func show(_ page: Page?, _ now: Snapshot, wordsGo: Bool, fades: Bool = false) {
    let isAnother = page?.picture != self.page?.picture && wordsGo || fades
    if page?.layout != self.page?.layout || isAnother { pictures += 1 }
    (self.page, self.now) = (page, now)
  }
}
