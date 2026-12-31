import Pages
import Promises

/// How a page leaves for the next, which comes by the same movement.
public struct Leaving: Sendable, Equatable {
  public var motion: Motion
  public var back: Bool
  /// The page that comes has a view.
  public var toView: Bool
  /// And this one has none.
  public var bringsView: Bool
  /// A finger took it part of the way already, and it goes on from there.
  public var dragged: Bool
  /// Nothing slides, for someone who asked for less motion. The page goes as one, its view with its
  /// words, and only then does the next one come, all of it in its place (`Shown.goes`).
  public let asOne: Bool
  /// The view goes down on its way to the next page, off the place of its words.
  public internal(set) var lowersView = false

  public init(
    _ motion: Motion, back: Bool, toView: Bool = false, bringsView: Bool = false,
    dragged: Bool = false, asOne: Bool = false
  ) {
    self.motion = motion
    self.back = back
    self.toView = toView
    self.bringsView = bringsView
    self.dragged = dragged
    self.asOne = asOne
  }

  /// When its picture begins to go, and is gone, in seconds. An old picture fading off another is seen as
  /// two windows. So it goes with the old words, or as fast as they do once the new one is there.
  public var pictureGoes: (from: Double, to: Double) {
    let from = toView ? StageNumbers.pictureWaits : 0
    return (from, from + motion.wordsLeave)
  }

  /// When the next words begin to come, and are there. Not before the view they stand on, and not while
  /// it's still in their place.
  public var wordsCome: (from: Double, to: Double) {
    if lowersView {
      let ends = motion.wordsLeave + StageNumbers.viewMoves
      return ((motion.wordsLeave + ends) / 2, ends)
    }
    guard bringsView, motion.wordsLeave > 0 else { return (motion.wordsLeave, motion.seconds) }
    let from = (pictureGoes.from + pictureGoes.to) / 2
    return (from, max(motion.seconds, from + StageNumbers.wordsComeIn))
  }

  /// When the view starts to slide between two pages that show it, and stands still. Down, it goes to
  /// where the old words were, so it waits for them to go.
  public func viewMoves(from old: Double, to new: Double) -> (from: Double, to: Double) {
    let from = new > old ? motion.wordsLeave : 0
    return (from, from + StageNumbers.viewMoves)
  }

  /// How far it goes to the side, in widths of the page. Below zero is to the left.
  public var goes: Double { back ? 1 : -1 }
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
  /// The page a finger dragged off, until it's out of sight. iPhone begins to take a page away later than
  /// it moves another, so after a stop the one that came stood over the one that went.
  public private(set) var left: Sheet?
  /// With Reduce Motion, the page before. It stands there whole while the one on show is drawn unseen, and
  /// goes before that's seen. Drawn only once this had gone, it left the screen empty for that long.
  public private(set) var goes: Sheet?
  /// It has begun to go.
  public private(set) var passes = false
  /// The page before had a view too, so this one's goes on from the height that stood at.
  public private(set) var viewGoesOn = false

  public init(_ page: Page?, _ now: Snapshot, leaving: Leaving) {
    (self.page, self.now, self.leaving) = (page, now, leaving)
  }

  /// The page that has been asked for and hasn't come yet.
  public var coming: Sheet? {
    next.flatMap { now in
      now.page.map { Sheet($0, now.now, visit: visit, pictures: pictures, .onShow) }
    }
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

  /// The page on show.
  public var top: Sheet? {
    page.map {
      Sheet($0, now, visit: visit, pictures: pictures, left == nil ? .onShow : .coming)
    }
  }

  /// What's drawn. Two lie side by side, or only one is seen.
  public var sheets: [Sheet] { [under, left, goes, top].compactMap(\.self) }

  /// The page on show is being drawn and isn't seen yet.
  public var waits: Bool { goes != nil && !passes }

  /// The page that's seen, and what belongs to no page goes by.
  public var seen: Sheet? { waits ? goes : top }

  /// The page on show has been drawn, so the one before goes and it comes. False when it has already.
  public mutating func pass() -> Bool {
    if !waits { return false }
    passes = true
    return true
  }

  /// It has come.
  public mutating func passed() { (goes, passes) = (nil, false) }

  /// A finger begins to drag the page on show off this one. It brings a picture of its own, so its view
  /// and its words move together.
  public mutating func uncover(_ page: Page?, _ now: Snapshot, scrolled: Double) {
    guard next == nil else { return }
    left = nil
    under = page.map {
      Sheet($0, now, visit: visit + 1, pictures: pictures + 1, .under, scrolled: scrolled)
    }
  }

  /// The page a finger dragged off is out of sight.
  public mutating func forgetLeft() { left = nil }

  /// It was let go too soon, and the page on show is back in its place. Not once it's leaving after all.
  public mutating func cover() { if next == nil { under = nil } }

  /// Another page is to come. Asked again before it has, the last one does.
  public mutating func turn(to page: Page?, _ now: Snapshot, leaving: Leaving) {
    (next, self.leaving) = ((page, now), leaving)
    asked += 1
  }

  /// It comes, now that the page on show has been drawn as it leaves. False when it has already. Two
  /// pages that show the same view have one between them, and only its height changes. `moving` is the
  /// light on its way, and `down` whether the view stands lower on the page that comes.
  public mutating func arrive(moving: Bool = false, down: Bool = false) -> Bool {
    guard let next else { return false }
    self.next = nil
    defer { (under, leaving.dragged) = (nil, false) }
    (left, viewGoesOn, leaving.lowersView) = (nil, false, false)
    if let under, leaving.dragged, under.page.id == next.page?.id {
      left = page.map { Sheet($0, now, visit: visit, pictures: pictures, .left, scrolled: 0) }
      (page, now, visit, pictures) = (next.page, next.now, under.visit, under.pictures)
      return true
    }
    if leaving.asOne, leaving.motion.seconds > 0 {
      // Another page asked for before this one was seen takes its place, and the same one goes.
      goes =
        goes ?? page.map { Sheet($0, now, visit: visit, pictures: pictures, .goes, scrolled: 0) }
      (page, now) = next
      (visit, pictures) = ((under?.visit ?? visit) + 1, (under?.pictures ?? pictures) + 1)
      return true
    }
    var stays = false
    if let page, let after = next.page {
      viewGoesOn = page.showsView && after.showsView
      leaving.lowersView = viewGoesOn && down && after.layout == .home
      stays = after.hasTheView(of: page, next.now, now, moving: moving)
    }
    let fades = leaving.motion.shape == .fade || next.page?.layout == .view
    if stays {
      (page, now) = next
    } else {
      show(next.page, next.now, wordsGo: true, fades: fades)
    }
    // One that was uncovered and didn't come is another page than the one that did.
    visit = (under?.visit ?? visit) + 1
    return true
  }

  /// One picture stays in sight for as long as it shows the same. Another hour or another window goes
  /// with the words that go: the sky went from day to night in one frame, under words made for the day.
  /// Where the words stay, it changes in its place, at once, as their color does. A page that goes by a
  /// fade takes its picture along, whatever it shows: the lock turned an evening to night in one frame,
  /// where nothing sinks.
  private mutating func show(_ page: Page?, _ now: Snapshot, wordsGo: Bool, fades: Bool = false) {
    let isAnother = page?.picture != self.page?.picture && wordsGo || fades
    if page?.layout != self.page?.layout || isAnother {
      pictures = (under?.pictures ?? pictures) + 1
    }
    (self.page, self.now) = (page, now)
  }
}
