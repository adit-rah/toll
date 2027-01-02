import Look
import Pages

/// The sizes of the phone and the words, and where on it a page begins and ends. Heights are from the
/// top of the screen unless they say otherwise.
public struct Room: Equatable, Sendable {
  public let width: Double
  /// Between the clock and the bar at the bottom.
  public let height: Double
  public let safeTop: Double
  public let safeBottom: Double
  public let text: TextSize

  public init(
    width: Double, height: Double, safeTop: Double, safeBottom: Double, text: TextSize
  ) {
    // A phone with nothing at its top but the clock says there's nothing there once the clock is
    // hidden. The page stands where it stood.
    let top = max(safeTop, StageNumbers.leastTop)
    (self.width, self.height, self.text) = (width, height - (top - safeTop), text)
    (self.safeTop, self.safeBottom) = (top, safeBottom)
  }

  public var between: Double { width - Metrics.margin * 2 }
  public var screen: Double { height + safeTop + safeBottom }
  public var isSmall: Bool { screen < StageNumbers.shortScreen }

  /// Where a page's own room begins: under the line with the way back.
  public func top(_ page: Page) -> Double { safeTop + (page.hasWayOutBar ? Metrics.tap : 0) }

  /// Where the first letter stands on a page that's read from the top.
  public func begins(_ page: Page) -> Double {
    guard page.layout == .home else { return safeTop + Metrics.Edge.top }
    let least = Metrics.Edge.leastTopOnTonight
    return safeTop
      + (text.isAccessibility
        ? max(least.largeText, isSmall ? least.small : 0)
        : isSmall ? least.small : Metrics.Edge.topOnTonight)
  }

  /// What's left under the last letter, up from the bottom of the screen.
  public func ends(_ page: Page, with last: BlockKind, night: Bool = false) -> Double {
    let last = last.isRows ? .list : last
    if page.tab != nil {
      // Tonight's rows have room under them, as they have between them, and a button has its own edge.
      // The smallest screen has less at night, so that its moon stays in sight over "Undo".
      let gap: Gap =
        page.layout == .home && last == .list
        ? night && !isSmall ? .groups : .introduces : .byButton
      return tabs + gap.rawValue
    }
    let plain = [.words, .note, .factLine, .list, .lead, .wordsButton].contains(last)
    let edge = plain ? Metrics.Edge.words : Metrics.Edge.button
    // With the keyboard up its top is the edge, and there's no bar of iPhone's under it.
    let hasBar = safeBottom > 0 && safeBottom < StageNumbers.leastKeyboard
    return hasBar ? edge : edge - Metrics.Edge.lessWithoutBar
  }

  /// From the bottom of the screen to the top of the bar of tabs, and to the bottom of it.
  public var tabs: Double { Metrics.Tabs.height + underTabs }
  public var underTabs: Double { isSmall ? Metrics.Tabs.aroundSmall : Metrics.Tabs.around }

  /// Nothing of the view that has to be seen stands over this: the clock and the way back do.
  public func clear(_ page: Page) -> Double { top(page) + Metrics.View.underClock }

  /// The highest a page's words may begin with a view still over them.
  public func highestLand(_ page: Page) -> Double {
    clear(page) + Metrics.View.leastSky + Metrics.View.skylineAlone
  }

  /// Whether a page has its view over the land, by where its words end in the sky and where they begin
  /// on the land. Words that need the room of it are read without one.
  public func hasView(_ page: Page, words: Double?, land: MeasuredLand?) -> Bool {
    switch page.layout {
    case .list: return false
    case .view:
      return page.light != .paper && !page.showsWindowAmongWords(text)
        && land.map { $0.level != .reading } ?? false
    case .home:
      if page.light == .paper { return false }
      let isHigh = land.map { $0.begins >= highestLand(page) } ?? true
      guard text.isAccessibility, let words, let land else { return isHigh }
      return land.begins - words >= Metrics.View.leastBetween
    }
  }

  /// Where the land begins on Tonight. It stays there whatever the page says, unless that needs more.
  /// Large words have the view between them, and it scrolls with them.
  public func tonight(_ first: Double?) -> Double {
    let usual = stands(.low) ?? screen
    guard let first else { return usual }
    return text.isAccessibility ? first : min(usual, first)
  }
}

/// Where the land of a page begins, by where its first letter on it was found.
public struct MeasuredLand: Equatable, Sendable {
  /// On a page with a view that's its level, where its view stands, and not its words.
  public let begins: Double
  public let level: Level
  public let isTonights: Bool

  /// Tonight's whole view stands on the low level, the same on each page that has it.
  public var hasTonightsView: Bool { isTonights || level == .low }

  public init(_ first: Double, on page: Page, in room: Room) {
    isTonights = page.layout == .home
    level = isTonights ? .low : room.level(page, at: first)
    begins = isTonights ? first : room.stands(level) ?? first
  }

  fileprivate init(tonights begins: Double) {
    (self.begins, level, isTonights) = (begins, .low, true)
  }
}

extension Room {
  /// The land to draw a page's view on. Until the page has been measured it's the page before's, and the
  /// view stays as it was there: Tonight's land has a line of its own, and read as another page's it sent
  /// the view up before it went down.
  public func land(_ measured: MeasuredLand?, on page: Page) -> MeasuredLand {
    if page.layout == .home || measured?.isTonights == true {
      return MeasuredLand(
        tonights: tonight(measured.flatMap { $0.isTonights ? $0.begins : nil }))
    }
    return measured ?? MeasuredLand(screen, on: page, in: self)
  }
}

extension Column {
  /// Where a page's column begins and ends, in its own room. What stays put under it is its foot.
  public struct Ends: Equatable, Sendable {
    public let layout: Page.Layout
    /// Where it begins when it's read from the top.
    public let begins: Double
    public let ends: Double
    /// Where it may stand under a view.
    public let levels: [Standing]
    /// The view among large words.
    public let between: Double
  }

  /// `foot` is what stays put under it, if anything does, and `level` the one it has while it's open.
  public static func ends(
    of page: Page, _ pieces: [Piece], over foot: [Piece], in room: Room, night: Bool = false,
    has level: Level? = nil
  ) -> Ends {
    let last = pieces.last?.kind ?? .other
    let under =
      if let first = foot.first {
        BlockKind.gap(last, first.kind, on: page.layout).between(0, first.empty.above)
      } else {
        // The bar of tabs is a foot too.
        room.ends(page, with: last, night: night) - (page.tab == nil ? 0 : room.tabs)
      }
    return Ends(
      layout: page.layout, begins: room.begins(page) - room.top(page), ends: under,
      levels: room.levels(page, has: level),
      between: page.layout == .home && room.text.isAccessibility ? Metrics.View.amongLargeWords : 0)
  }

  /// The foot itself, down to the bottom of the screen.
  public static func ends(of page: Page, foot: [Piece], in room: Room) -> Ends {
    Ends(
      layout: page.layout, begins: foot.first?.empty.above ?? 0,
      ends: room.ends(page, with: foot.last?.kind ?? .other), levels: [], between: 0)
  }

  public init(_ pieces: [Piece], _ ends: Ends, room: Double) {
    self.init(
      pieces, on: ends.layout, begins: ends.begins, ends: ends.ends, room: room,
      levels: ends.levels,
      between: ends.between)
  }
}
