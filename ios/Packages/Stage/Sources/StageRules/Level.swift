import Look
import Pages

/// Where a page's first words stand, and with them its view. There are four heights and no other, so that
/// one page after another has its title in the same place. This is the one place where a page's is chosen:
/// by how much is on it, the pages it's one of, the phone and the size of its words.
public enum Level: Sendable, Equatable, CaseIterable {
  /// Tonight's, where the view stands too: what opens from there changes the words and nothing else.
  case low
  case middle
  case high
  /// Large words stand on the bottom, as high as they need, and keep the view that's left over them.
  case byItsWords
  /// From the top, with no view.
  case reading
}

/// How far down a page's first letter may stand, and how far up it may go from there for words that need
/// a little more. Heights are in the page's own room, from its top.
public struct Standing: Sendable, Equatable {
  public let level: Level
  let lowest: Double
  let highest: Double
}

extension Page.Flow {
  /// The level of its fullest page, so nothing moves from its first to its last.
  var level: Level {
    switch self {
    case .setup, .review: .high
    case .change, .learning, .widget: .middle
    }
  }
}

extension Room {
  /// From the top of the screen. The view of a page on this level stands there, whatever its words do.
  /// Nil where the words decide.
  public func stands(_ level: Level) -> Double? {
    let fromBottom: (usual: Double, small: Double)
    switch level {
    case .low: fromBottom = Metrics.View.low
    case .middle: fromBottom = Metrics.View.middle
    case .high: fromBottom = Metrics.View.high
    case .byItsWords, .reading: return nil
    }
    return screen - (isSmall ? fromBottom.small : fromBottom.usual)
  }

  /// The levels a page may take, the one it would rather have first. One that's open keeps the one it
  /// has: a tick, an answer or a line that says what went wrong never moves its title and its view. It
  /// goes higher only for words that have no room under it.
  func levels(_ page: Page, has held: Level? = nil) -> [Standing] {
    guard page.layout == .view, page.light != .paper, !page.showsWindowAmongWords(text) else {
      return []
    }
    let top = top(page)
    if text.isAccessibility {
      return [Standing(level: .byItsWords, lowest: .infinity, highest: highestLand(page) - top)]
    }
    let all: [Level] = [.low, .middle, .high]
    let first = held ?? page.flow?.level ?? .low
    return all.drop { $0 != first }.compactMap { level in
      stands(level).map {
        Standing(level: level, lowest: $0 - top, highest: $0 - top - Metrics.View.wordsMayRise)
      }
    }
  }

  /// The level of a page whose first letter was found here, from the top of the screen.
  public func level(_ page: Page, at first: Double) -> Level {
    // Measured, it may be off by a part of a point.
    levels(page).first { first - top(page) >= $0.highest - 0.5 }?.level ?? .reading
  }
}

extension Room {
  /// Where Tonight's words usually are, for a page with its sky that was opened before it was seen.
  public var wordsOnTonight: (x: Double, y: Double, width: Double, height: Double) {
    let size = StageNumbers.wordsOnTonight
    let top = safeTop + (isSmall ? Metrics.Edge.leastTopOnTonight.small : Metrics.Edge.topOnTonight)
    return (Metrics.margin, top, size.width, size.height)
  }
}

extension Page {
  /// Whether all of the sky behind it is Tonight's: the person's own view at this hour, where Tonight has
  /// it. Then its light hangs there too, and what opens from Tonight changes nothing but the words.
  public func hasTonightsSky(_ land: MeasuredLand) -> Bool {
    if layout == .home { return id == .tonight }
    return layout == .view && land.hasTonightsView && picture == nil && evening == nil
      && light != .paper && [.absent, .byTheClock].contains(skyLight)
  }

  /// The light that's seen in its sky.
  public func light(over land: MeasuredLand) -> SkyLight {
    hasTonightsSky(land) ? .byTheClock : skyLight
  }
}
