import Pages
import Promises

/// How a page leaves for the next, which comes by the same movement.
public struct Leaving: Sendable, Equatable {
  public var motion: Motion
  public var back: Bool
  /// The page that comes has a view.
  public var toView: Bool
  /// How much of the way a finger has taken it already, in widths of the page.
  public var dragged: Double?

  public init(_ motion: Motion, back: Bool, toView: Bool = false, dragged: Double? = nil) {
    self.motion = motion
    self.back = back
    self.toView = toView
    self.dragged = dragged
  }

  /// How far it still has to go to the side, in widths of the page. Below zero is to the left.
  public var goes: Double { back ? 1 - (dragged ?? 0) : -1 }
}

/// A page as it's drawn, with what it's told apart from another by, and its picture from another.
public struct Sheet: Sendable {
  public let page: Page
  public let now: Snapshot
  public let visit: Int
  public let pictures: Int
  /// How far down it was when they left it. Nil for the page on show, which says so itself.
  public let scrolled: Double?

  /// A finger uncovers it, and it isn't the page on show yet.
  public var isUnder: Bool { scrolled != nil }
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
  /// The page the arrow leads to, while a finger drags this one off it. Let go, it's the page on show, as
  /// it is: nothing is drawn anew under the finger.
  public private(set) var under: Sheet?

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

  /// What's drawn. The two lie side by side, so neither covers the other.
  public var sheets: [Sheet] {
    let top = page.map {
      Sheet(page: $0, now: now, visit: visit, pictures: pictures, scrolled: nil)
    }
    return [under, top].compactMap(\.self)
  }

  /// A finger begins to drag the page on show off this one. It brings a picture of its own, so its view
  /// and its words move together.
  public mutating func uncover(_ page: Page?, _ now: Snapshot, scrolled: Double) {
    guard next == nil else { return }
    under = page.map {
      Sheet(page: $0, now: now, visit: visit + 1, pictures: pictures + 1, scrolled: scrolled)
    }
  }

  /// It was let go too soon, and the page on show is back in its place. Not once it's leaving after all.
  public mutating func cover() { if next == nil { under = nil } }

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
    defer { (under, leaving.dragged) = (nil, nil) }
    if let under, leaving.dragged != nil, under.page.id == next.page?.id {
      (page, now, visit, pictures) = (next.page, next.now, under.visit, under.pictures)
      return true
    }
    // The land of a page with a view is as high as its words, so the view goes with them.
    let goesOn = moving && page?.layout == .view
    let fades = leaving.motion.shape == .fade || next.page?.layout == .view && !goesOn
    show(next.page, next.now, wordsGo: true, fades: fades)
    // One that was uncovered and didn't come is another page than the one that did.
    visit = (under?.visit ?? visit) + 1
    return true
  }

  /// One picture stays in sight for as long as it shows the same. Another hour or another window goes
  /// with the words that go: the sky went from day to night in one frame, under words made for the day.
  /// Where the words stay, it changes in its place, at once, as their color does. A page that goes by a
  /// fade takes its picture along, whatever it shows: with Reduce Motion the lock turned an evening to
  /// night in one frame, since nothing sinks there.
  private mutating func show(_ page: Page?, _ now: Snapshot, wordsGo: Bool, fades: Bool = false) {
    let isAnother = page?.picture != self.page?.picture && wordsGo || fades
    if page?.layout != self.page?.layout || isAnother {
      pictures = (under?.pictures ?? pictures) + 1
    }
    (self.page, self.now) = (page, now)
  }
}
