import Foundation
import Look
import Promises
import ShopRules
import Stage
import StageRules
import SwiftUI
import WidgetRules
import WidgetViews
import WindowDrawing
import WindowEngine

/// Puts the windows behind the pages: it turns what the stage asks for into what the window draws.
public struct PageWindows {
  /// False for a render at a made-up moment: a running window keeps time by the phone's clock.
  let runs: Bool

  public init(runs: Bool) { self.runs = runs }

  @MainActor @ViewBuilder public func view(_ backdrop: StageBackdrop) -> some View {
    if case .friend(let friend) = backdrop.picture {
      FriendWindowView(
        friend, now: backdrop.snapshot.now, sky: backdrop.snapshot.sky,
        behind: backdrop.thumbnail ? nil : backdrop.words)
    } else if let says = backdrop.widget {
      WidgetFace(
        WidgetCard(
          lead: says.title.text, big: says.detail?.text,
          voice: [says.title, says.detail].compactMap { $0?.voice }.joined(separator: " ")),
        facts(backdrop), compact: true
      ) { _, face in face }
    } else if case .shared = backdrop.picture {
      SharedView(facts(backdrop))
    } else {
      let facts = facts(backdrop)
      GeometryReader { space in
        WindowView(
          facts, style: backdrop.thumbnail && !backdrop.moves ? .widget : .screen,
          horizon: backdrop.horizon, words: backdrop.words, buttons: backdrop.buttons,
          runs: runs && !backdrop.thumbnail,
          ahead: facts.now.timeIntervalSince(backdrop.snapshot.now),
          pull: pull(backdrop.pulled, facts, backdrop, space.size),
          arriving: arriving(backdrop, space.size), clearTop: backdrop.clearTop)
      }
    }
  }

  /// The moment to play, from the window as it was.
  private func arriving(_ backdrop: StageBackdrop, _ size: CGSize) -> WindowView.Arriving? {
    guard let moment = backdrop.arriving, !backdrop.thumbnail else { return nil }
    var before = facts(backdrop)
    before.now = moment.from
    before.span = moment.span
    return WindowView.Arriving(
      kind: moment.kind == .set ? .set : .rise, from: before,
      pull: pull(moment.pulled, before, backdrop, size))
  }

  /// The ink the window wants for the words the page put on it, and the color it ends in.
  @MainActor public func sky(_ backdrop: StageBackdrop, _ size: CGSize) -> SkyLook? {
    var asked = facts(backdrop)
    asked.now = Redraw.still(asked.now, span: asked.span)
    let place = placement(backdrop, size)
    if case .friend = backdrop.picture { return look(backdrop, asked, place) }
    // One page asks three times each time it's drawn, and a window takes a while to work out.
    if let last = Self.last, last.facts == asked, last.place == place { return last.look }
    let look = look(backdrop, asked, place)
    Self.last = (asked, place, look)
    return look
  }

  @MainActor private static var last: (facts: WindowFacts, place: Placement, look: SkyLook)?

  private func look(_ backdrop: StageBackdrop, _ facts: WindowFacts, _ place: Placement) -> SkyLook
  {
    let picture =
      if case .friend(let friend) = backdrop.picture {
        WindowEngine().friend(
          friend, now: backdrop.snapshot.now, sky: backdrop.snapshot.sky,
          behind: place)
      } else {
        WindowEngine().draw(facts, place)
      }
    let ink: SkyInk =
      switch picture.ink {
      case .light: .light
      case .dark: .dark
      case .locked: .locked
      }
    return SkyLook(ink, ground: color(picture.ground))
  }

  /// How far down the window draws the light for a finger that has pulled it some points.
  private func pull(
    _ points: Double, _ facts: WindowFacts, _ backdrop: StageBackdrop, _ size: CGSize
  ) -> Double {
    guard points > 0 else { return 0 }
    let all = WindowEngine().pullDistance(facts, placement(backdrop, size))
    return all > 0 ? min(1, points / all) : 0
  }

  private func placement(_ backdrop: StageBackdrop, _ size: CGSize) -> Placement {
    let words = backdrop.words.map {
      Box(x: $0.minX, y: $0.minY, width: $0.width, height: $0.height)
    }
    var place = Placement(
      width: size.width, height: size.height, horizon: backdrop.horizon, words: words)
    place.clearTop = backdrop.clearTop
    return place
  }

  private func color(_ tint: Tint) -> RGB {
    let byte = { (part: Double) in UInt32((min(1, max(0, part)) * 255).rounded()) }
    return RGB(byte(tint.red) << 16 | byte(tint.green) << 8 | byte(tint.blue))
  }

  private func facts(_ backdrop: StageBackdrop) -> WindowFacts {
    let now = backdrop.snapshot
    var window = now.window
    var time = now.now
    let moves = WindowLife.alive(
      backdrop.moves, movingDetails: (now.own[.shop] ?? Shelf()).movingDetails,
      lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
    // Shown as it will be shared, whatever the person's own evening looks like.
    if case .shared(let view) = backdrop.picture {
      return ShareCut.facts(view, film: moves)
    }
    if case .window(let other, let hour) = backdrop.picture {
      window = other
      time = SkySpan.moment(hour, in: backdrop.span, now)
    }
    return WindowFacts(
      window: window, now: time, span: backdrop.span, sky: now.sky,
      moves: moves)
  }
}
