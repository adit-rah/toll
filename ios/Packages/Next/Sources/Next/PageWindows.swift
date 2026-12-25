import Foundation
import Look
import Promises
import Stage
import StageRules
import SwiftUI
import WindowDrawing
import WindowEngine

/// Puts the windows behind the pages: it turns what the stage asks for into what the window draws.
struct PageWindows {
  /// False for a render at a made-up moment: a running window keeps time by the phone's clock.
  let runs: Bool

  @MainActor @ViewBuilder func view(_ backdrop: StageBackdrop) -> some View {
    if case .friend(let friend) = backdrop.picture {
      FriendWindowView(friend, now: backdrop.snapshot.now, sky: backdrop.snapshot.sky)
    } else {
      WindowView(
        facts(backdrop), style: backdrop.thumbnail && !backdrop.moves ? .widget : .screen,
        horizon: backdrop.horizon, words: backdrop.words, runs: runs && !backdrop.thumbnail)
    }
  }

  /// The ink the window wants for the words the page put on it, and the color it ends in.
  func sky(_ backdrop: StageBackdrop, _ size: CGSize) -> SkyLook? {
    if case .friend = backdrop.picture { return nil }
    let words = backdrop.words.map {
      Box(x: $0.minX, y: $0.minY, width: $0.width, height: $0.height)
    }
    let placement = Placement(
      width: size.width, height: size.height, horizon: backdrop.horizon, words: words)
    let picture = WindowEngine().draw(facts(backdrop), placement)
    let ink: SkyInk =
      switch picture.ink {
      case .light: .light
      case .dark: .dark
      case .locked: .locked
      }
    return SkyLook(ink, ground: color(picture.ground))
  }

  private func color(_ tint: Tint) -> RGB {
    let byte = { (part: Double) in UInt32((min(1, max(0, part)) * 255).rounded()) }
    return RGB(byte(tint.red) << 16 | byte(tint.green) << 8 | byte(tint.blue))
  }

  private func facts(_ backdrop: StageBackdrop) -> WindowFacts {
    let now = backdrop.snapshot
    var window = now.window
    var time = now.now
    if case .window(let other, let hour) = backdrop.picture {
      window = other
      time =
        now.calendar.date(bySettingHour: hour.hour, minute: hour.minute, second: 0, of: now.now)
        ?? now.now
    }
    return WindowFacts(
      window: window, now: time, span: backdrop.span, sky: now.sky,
      moves: backdrop.moves && !ProcessInfo.processInfo.isLowPowerModeEnabled)
  }
}
