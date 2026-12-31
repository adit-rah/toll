import Foundation
import Promises

/// The light on its way behind a page: the evening and the night it goes between, as that page has them.
public struct Arriving: Sendable, Equatable {
  public let turns: [Arrival.Turn]
  let evening: WindowFacts
  let night: WindowFacts
  /// Where the light stood as apps were locked.
  public let stood: Placement.Light

  public init(
    _ turns: [Arrival.Turn], evening: WindowFacts, night: WindowFacts, stood: Placement.Light
  ) {
    (self.turns, self.evening, self.night, self.stood) = (turns, evening, night, stood)
  }

  public var began: ContinuousClock.Instant? { turns.first?.began }

  /// `light` is where it stands, if that isn't where it stood as apps were locked.
  public func evening(on page: Placement, light: Placement.Light? = nil) -> Picture {
    var place = page
    (place.night, place.light) = (false, light ?? stood)
    return WindowEngine().draw(evening, place)
  }

  public func night(on page: Placement) -> Picture {
    var place = page
    place.night = true
    return WindowEngine().draw(night, place)
  }

  /// Where the page has the light, if that isn't where the evening has it.
  public func goesTo(on page: Placement) -> Box? {
    guard turns.last?.kind == .rise, page.light != stood else { return nil }
    return Depths(evening(on: page, light: page.light).below).sheet
  }

  /// What the hour does to a page it goes to. Nil for the page it comes from, which goes as it is.
  public func hour(on page: Placement) -> HourTurn? {
    guard (turns.last?.kind == .set) == page.night else { return nil }
    return HourTurn(
      turns, evening: evening(on: page), night: night(on: page), page: goesTo(on: page),
      words: page.words)
  }
}

/// How the hour turns behind a page while the light moves: when its colors do, and when the words on the
/// sky may take the ink of the hour it goes to. Everything on the page goes by this one progress, so
/// no part of it is day while another is night.
public struct HourTurn: Sendable, Equatable {
  /// When the colors begin to turn, and have, in seconds after the light began to move.
  public let begins: Double
  public let ends: Double
  /// The ink of the hour it comes from, and when the new one reads on the sky from then on.
  public let before: Ink
  public let reads: Double
  /// The old ink doesn't read either until then, so no words stand on the sky before that.
  public let wordsWait: Bool

  init?(
    _ turns: [Arrival.Turn], evening: Picture, night: Picture, page: Box?, words: [Box]
  ) {
    guard let last = turns.last else { return nil }
    let sky = TurningSky(turns, evening: evening, night: night, page: page, words)
    let new = last.kind == .set ? night.ink : evening.ink
    let before = last.kind == .set ? evening.ink : night.ink
    self.before = before
    let steps = Int((sky.seconds * Self.steps).rounded(.up))
    let seconds = { (step: Int) in Double(step) / Self.steps }
    // As well as it reads once all is still, where that's less.
    let least = min(Tuning.contrast, sky.contrast(of: new, after: sky.seconds))
    let unread = (0...steps).last {
      let now = sky.contrast(of: new, after: seconds($0))
      return now < least && (sky.inkTurns || now < sky.contrast(of: before, after: seconds($0)))
    }
    let reads = unread.map { min($0 + 1, steps) } ?? 0
    self.reads = seconds(reads)
    wordsWait =
      sky.inkTurns
      && (0..<reads).contains { sky.contrast(of: before, after: seconds($0)) < least }
    let nights = (0...steps).map { sky.frame(after: seconds($0)).night }
    // Undone before the night had come, it has nowhere to turn to.
    let turnsAtAll = nights.contains { $0 != nights[0] }
    begins = turnsAtAll ? seconds(nights.lastIndex(of: nights[0]) ?? 0) : 0
    ends = turnsAtAll ? seconds(nights.firstIndex(of: nights[steps]) ?? steps) : 0
  }

  private static let steps = 30.0
}

/// The sky behind a page's words as it's drawn while the light moves.
struct TurningSky {
  let turns: [Arrival.Turn]
  private let began: ContinuousClock.Instant
  let inkTurns: Bool
  private let evening: [Tint]
  private let night: [Tint]
  private let points: [Point]
  private let depths: Depths
  private let allGone: Double
  private let page: Box?

  init(
    _ turns: [Arrival.Turn], evening: Picture, night: Picture, page: Box?, _ words: [Box]
  ) {
    // One that waits to begin is worked out as if it did now.
    let start = turns.last?.began ?? .now
    began = start
    self.turns = turns.map {
      Arrival.Turn($0.kind, began: $0.began ?? start, seconds: $0.seconds)
    }
    self.page = page
    inkTurns = Arrival.inkTurns(evening, night)
    (depths, allGone) = (Depths(evening.below), evening.allGone)
    points = Words.points(words, over: evening.horizon)
    self.evening = Words.behind(depths.sky, points)
    self.night = Words.behind(Depths(night.below).sky, points)
  }

  var seconds: Double { turns.last?.seconds ?? 0 }

  func frame(after seconds: Double) -> Arrival.Frame {
    return Arrival.frame(
      of: turns, at: began.advanced(by: .seconds(seconds)), inkTurns: inkTurns)
  }

  /// Between the words and the worst of the sky behind them.
  func contrast(of ink: Ink, after seconds: Double) -> Double {
    let color = Words.color(ink)
    return behind(after: seconds).map { color.contrast(with: $0) }.min() ?? 21
  }

  private func behind(after seconds: Double) -> [Tint] {
    let frame = frame(after: seconds)
    let moved = depths.moved(frame, allGone: allGone, page: page)
    let light = depths.light.map { (element: $0, box: $0.outline.bounds) }
    return points.indices.map { i in
      let sky = evening[i].mixed(night[i], frame.night)
      let at = Point(points[i].x - moved.x, points[i].y - moved.y)
      let lit = light.reduce(sky) { $1.element.over($0, at: at, in: $1.box) }
      return sky.mixed(lit, frame.light)
    }
  }
}
