import Foundation
import Look
import Pages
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
  /// How far the pages' clock is from the phone's: a film of another hour.
  let ahead: TimeInterval
  /// So that no bird comes for everyone at the same second.
  let seed: Int

  public init(runs: Bool, ahead: TimeInterval = 0, seed: Int = 0) {
    (self.runs, self.ahead, self.seed) = (runs, ahead, seed)
  }

  @MainActor @ViewBuilder public func view(_ backdrop: StageBackdrop) -> some View {
    if case .friend(let friend) = backdrop.picture {
      FriendWindowView(
        friend, now: backdrop.snapshot.now, sky: backdrop.snapshot.sky,
        behind: backdrop.thumbnail ? nil : placement(backdrop))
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
      WindowView(
        facts, placement(backdrop), runs: runs && !backdrop.thumbnail,
        ahead: facts.now.timeIntervalSince(backdrop.snapshot.now), clock: ahead,
        arriving: arriving(backdrop),
        goesOn: backdrop.goesOn)
    }
  }

  /// The light on its way, between the evening and the night it was seen in.
  private func arriving(_ backdrop: StageBackdrop) -> Arriving? {
    guard let moment = backdrop.arriving, !backdrop.thumbnail else { return nil }
    // The evening goes on as it was while it turns into the night, and the night stands still.
    let seen = { (seen: PictureMoment.Seen, moves: Bool) in
      var facts = facts(backdrop, pageMoves: moves)
      (facts.now, facts.span) = (seen.now, seen.span)
      return facts
    }
    // Where no light went down, the one that comes up is the page's own.
    let hadNone = moment.stood == .absent && moment.turns.last?.kind == .rise
    return Arriving(
      moment.turns.map {
        Arrival.Turn($0.kind == .set ? .set : .rise, began: $0.began, seconds: $0.seconds)
      },
      evening: seen(moment.evening, true), night: seen(moment.night, false),
      stood: light(hadNone ? backdrop.skyLight : moment.stood))
  }

  /// The ink the window wants for the words the page put on it, and the color it ends in.
  @MainActor public func sky(_ backdrop: StageBackdrop, _ size: CGSize) -> SkyLook? {
    var asked = facts(backdrop)
    asked.now = Redraw.still(asked.now, span: asked.span)
    let place = placement(backdrop, size)
    if case .friend = backdrop.picture { return look(backdrop, asked, place) }
    // One page asks three times each time it's drawn, and a window takes a while to work out.
    // Two, for the page that goes and the one that comes.
    let asks = Asked(facts: asked, place: place, arriving: arriving(backdrop))
    if let known = Self.known.first(where: { $0.asked == asks }) { return known.look }
    let look = look(backdrop, asked, place)
    Self.known = Self.known.suffix(1) + [(asks, look)]
    return look
  }

  private struct Asked: Equatable {
    let facts: WindowFacts
    let place: Placement
    let arriving: Arriving?
  }

  @MainActor private static var known: [(asked: Asked, look: SkyLook)] = []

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
    let hour = Hour.mixed(
      Time.allCases.map { (hour: named($0), share: picture.hours[$0] ?? 0) })
    let turn = arriving(backdrop)?.hour(on: place).map {
      SkyLook.Turn(
        begins: $0.begins, ends: $0.ends, before: ink($0.before), reads: $0.reads,
        wordsWait: $0.wordsWait)
    }
    return SkyLook(
      ink(picture.ink), ground: color(picture.ground), hour: hour, horizon: picture.horizon,
      turn: turn)
  }

  private func ink(_ ink: Ink) -> SkyInk {
    switch ink {
    case .light: .light
    case .dark: .dark
    case .locked: .locked
    }
  }

  private func named(_ time: Time) -> Hour {
    switch time {
    case .eve: .evening
    case .late: .late
    case .lock: .locked
    case .day: .day
    case .dawn: .dawn
    }
  }

  private func placement(_ backdrop: StageBackdrop, _ size: CGSize = .zero) -> Placement {
    let box = { (r: CGRect) in Box(x: r.minX, y: r.minY, width: r.width, height: r.height) }
    return Placement(
      width: size.width, height: size.height,
      style: backdrop.thumbnail && !backdrop.moves ? .widget : .screen,
      land: backdrop.landBegins, home: backdrop.holdsStill,
      light: backdrop.thumbnail ? .hanging(Placement.smallLight) : light(backdrop.skyLight),
      evening: backdrop.evening, night: backdrop.afterLock, words: backdrop.words.map(box),
      buttons: backdrop.buttons.map(box))
  }

  private func light(_ light: Page.SkyLight) -> Placement.Light {
    switch light {
    case .absent: .none
    case .byTheClock: .clock
    case .standing(let heights): .standing(heights)
    }
  }

  private func color(_ tint: Tint) -> RGB {
    let byte = { (part: Double) in UInt32((min(1, max(0, part)) * 255).rounded()) }
    return RGB(byte(tint.red) << 16 | byte(tint.green) << 8 | byte(tint.blue))
  }

  private func facts(_ backdrop: StageBackdrop, pageMoves: Bool? = nil) -> WindowFacts {
    let now = backdrop.snapshot
    var window = now.window
    var time = now.now
    let moves = WindowLife.alive(
      pageMoves ?? backdrop.moves, movingDetails: (now.own[.shop] ?? Shelf()).movingDetails,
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
      moves: moves, seed: seed)
  }
}
