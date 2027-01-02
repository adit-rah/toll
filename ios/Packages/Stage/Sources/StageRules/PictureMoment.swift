import Foundation
import Pages
import Promises

/// The light going down as apps are locked by hand, or coming up as that's undone or in the morning.
/// There's one of it, held over the pages and begun by what the lock did. Every page that has the view
/// draws it by the same clock, so a page that comes meanwhile has the light where it is by then.
public struct PictureMoment: Sendable, Equatable {
  public enum Kind: Sendable, Equatable { case set, rise }

  public struct Turn: Sendable, Equatable {
    public let kind: Kind
    /// When it's first seen to move. Nil until the page it moves on has been drawn: a page that took half
    /// a second to come had missed the start of it, and was day at once.
    public fileprivate(set) var began: ContinuousClock.Instant?
    public var seconds: Double {
      kind == .set ? StageNumbers.lightSets : StageNumbers.lightRises
    }
  }

  /// What a window is drawn for.
  public struct Seen: Sendable, Equatable {
    public let now: Date
    public let span: Span?
  }

  /// One, or more when it's undone or locked again before it's over: each goes on from where the last
  /// one had the light.
  public private(set) var turns: [Turn]
  public let evening: Seen
  public let night: Seen
  /// Where the light stood on the page that locked.
  public private(set) var stood: Page.SkyLight

  /// When the last of it has faded off the page's own picture.
  public var ends: ContinuousClock.Instant? {
    turns.last.flatMap { turn in
      turn.began?.advanced(by: .seconds(turn.seconds + StageNumbers.fade))
    }
  }

  public var hasBegun: Bool { turns.last?.began != nil }

  /// The page is there, so the light begins to move.
  public mutating func begin(at moment: ContinuousClock.Instant) {
    for turn in turns.indices where turns[turn].began == nil { turns[turn].began = moment }
  }

  /// Itself, unless it's over by now. One whose page never came has no end: the app was left just as
  /// apps were locked, and in the morning the light came up on the evening before.
  public func still(
    from was: Snapshot, to now: Snapshot, at moment: ContinuousClock.Instant
  ) -> PictureMoment? {
    if let ends { return moment < ends ? self : nil }
    return now.now.timeIntervalSince(was.now) < StageNumbers.setStillFresh ? self : nil
  }

  /// What begins between one look at things and the next, if anything does. Each is seen only as it
  /// happens: someone who comes back later finds the picture as it is by then. `playing` is what's
  /// still under way, `page` the one on show and `light` what's seen in its sky, where its page doesn't
  /// say so itself.
  public static func next(
    after playing: PictureMoment?, _ was: Snapshot, _ now: Snapshot, on page: Page?,
    light: Page.SkyLight? = nil, at moment: ContinuousClock.Instant
  ) -> PictureMoment? {
    let playing = playing?.still(from: was, to: now, at: moment)
    if let evening = locked(was, now) {
      var next =
        playing
        ?? PictureMoment(
          turns: [], evening: evening, night: Seen(now: now.now, span: SkySpan.of(now)),
          stood: .absent)
      next.turns.append(Turn(kind: .set))
      // A page for reading has no light. Behind it the evening has it.
      next.stood =
        page.map { $0.layout == .list ? .byTheClock : light ?? $0.skyLight } ?? .byTheClock
      return next
    }
    let rises = Turn(kind: .rise)
    if isUndone(was, now, playing) {
      if var playing {
        playing.turns.append(rises)
        return playing
      }
      return PictureMoment(
        turns: [rises], evening: Seen(now: now.now, span: SkySpan.of(now)),
        night: Seen(now: was.now, span: SkySpan.of(was)), stood: .absent)
    }
    return isOver(was, now).map {
      PictureMoment(
        turns: [rises], evening: Seen(now: now.now, span: SkySpan.of(now, home: true)),
        night: $0, stood: .absent)
    }
  }

  /// The evening that was on show, if the night's lock has just come on.
  private static func locked(_ was: Snapshot, _ now: Snapshot) -> Seen? {
    let daytime = now.lock.isOnlyDaytime(usual: now.usual, at: now.now, in: now.calendar)
    guard !was.lock.isLocked, now.lock.isLocked, !daytime, let span = now.lock.span,
      now.now.timeIntervalSince(span.lock) < StageNumbers.setStillFresh
    else { return nil }
    // The night it was drawn for, not the one that has begun: locked early by hand, that one's sky is
    // all but dark a second before, and an evening went to night in one frame.
    return Seen(now: min(was.now, span.lock - 1), span: SkySpan.of(was))
  }

  /// "Undo", or whatever else unlocks while the light is still going down.
  private static func isUndone(
    _ was: Snapshot, _ now: Snapshot, _ playing: PictureMoment?
  ) -> Bool {
    guard was.lock.isLocked, !now.lock.isNight else { return false }
    if playing?.turns.last?.kind == .set { return true }
    guard case .locked(let locked) = was.lock.state, let until = locked.undoUntil else {
      return false
    }
    return now.now <= until
  }

  /// The night as it ended or was left, if this is the first look since, whether the lock was on at the
  /// last one or not yet.
  private static func isOver(_ was: Snapshot, _ now: Snapshot) -> Seen? {
    guard !now.lock.isNight, let night = was.lock.span else { return nil }
    let hour = now.calendar.component(.hour, from: now.now)
    guard hour >= StageNumbers.riseFromHour, hour < StageNumbers.riseUntilHour else {
      return nil
    }
    let ended = was.now < night.unlock && night.unlock <= now.now
    let fresh = now.now.timeIntervalSince(night.unlock) < StageNumbers.riseStillFresh
    let upEarly = was.lock.isNight && night.lock <= was.now && now.now < night.unlock
    guard upEarly || ended && fresh else { return nil }
    return Seen(now: upEarly ? was.now : night.unlock - 1, span: night)
  }
}
