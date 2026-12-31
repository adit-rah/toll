import Foundation
import Pages
import Promises

/// A moment the window plays.
public struct PictureMoment: Sendable, Equatable {
  public enum Kind: Sendable, Equatable { case set, rise }
  public let kind: Kind
  /// The time and night of the picture it starts from: the one that was on show.
  public let from: Date
  public let span: Span?
  /// How many points down a finger had left the light in it.
  public var pulled = 0.0

  public var seconds: Double { kind == .set ? StageNumbers.lightSets : StageNumbers.lightRises }

  /// What plays between one look at things and the next, if anything. Each is seen only as it
  /// happens: someone who comes back later finds the picture as it is by then.
  public static func between(_ was: Snapshot, _ now: Snapshot, pulled: Double = 0)
    -> PictureMoment?
  {
    let daytime = now.lock.isOnlyDaytime(usual: now.usual, at: now.now, in: now.calendar)
    if !was.lock.isLocked, now.lock.isLocked, !daytime, let span = now.lock.span,
      now.now.timeIntervalSince(span.lock) < StageNumbers.setStillFresh
    {
      // The night it was drawn for, not the one that has begun: locked early by hand, that one's sky is
      // all but dark a second before, and an evening went to night in one frame.
      return PictureMoment(
        kind: .set, from: min(was.now, span.lock - 1), span: SkySpan.of(was), pulled: pulled)
    }
    // The first look once the night is over, whether the lock was on at the last one or not yet.
    guard !now.lock.isNight, let night = was.lock.span else { return nil }
    let hour = now.calendar.component(.hour, from: now.now)
    guard hour >= StageNumbers.riseFromHour, hour < StageNumbers.riseUntilHour else {
      return nil
    }
    let ended = was.now < night.unlock && night.unlock <= now.now
    let fresh = now.now.timeIntervalSince(night.unlock) < StageNumbers.riseStillFresh
    let upEarly = was.lock.isNight && night.lock <= was.now && now.now < night.unlock
    guard upEarly || ended && fresh else { return nil }
    // From the night as it ended, or as it was left.
    return PictureMoment(kind: .rise, from: upEarly ? was.now : night.unlock - 1, span: night)
  }
}

public enum WindowLife {
  /// The small life moves on Tonight, when choosing a window and in Windows. Everywhere else the
  /// same picture is still.
  public static func moves(_ page: Page) -> Bool {
    page.id == .tonight || page.id == windows
      || page.id.rawValue.hasPrefix("window-")
      || page.parts.contains { if case .windows = $0 { true } else { false } }
  }

  /// Whether it really does: "Moving details" and Low Power Mode each stop it.
  public static func alive(_ pageMoves: Bool, movingDetails: Bool, lowPower: Bool) -> Bool {
    pageMoves && movingDetails && !lowPower
  }

  /// The page a touch and hold on the picture opens. Nil where it opens none: anywhere but Tonight,
  /// and at night, when Windows is closed.
  public static func held(_ page: Page, _ now: Snapshot) -> PageID? {
    page.id == .tonight && !LightLevel.of(page, now).isNight ? windows : nil
  }

  static let windows = PageID("windows")

  /// From the time someone dims their lights until the lock, the app's screens are darker too.
  public static func dimsScreens(_ now: Snapshot) -> Bool {
    guard !now.lock.isNight,
      let at = now.tonight?.lines.first(where: { $0.line.kind == .dimLights })?.at
    else { return false }
    let since = now.now.timeIntervalSince(at)
    return since >= 0 && since < StageNumbers.dimAtMost
  }
}
