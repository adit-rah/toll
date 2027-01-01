import Foundation
import Promises

/// Where the one light is, from the minutes to the lock or since the unlock and nothing else. The
/// app, the widgets and the pictures to share all ask this. At the lock it's gone and so is its air:
/// the window plays that as it happens (`Arrival`).
public struct LightRule: Equatable, Sendable {
  /// How much of it has gone behind the skyline, in heights of itself: 1 is all of it, and below 0
  /// it stands clear.
  public var gone: Double
  /// 0 at its morning place, 1 at its evening place.
  public var across: Double
  /// How much of the air it warms is there. That outlasts it.
  public var air: Double
  /// How near its color is to the last one before it goes, and to the first one as it comes.
  public var last = 0.0
  public var first = 0.0

  /// Clear of everything, for a page that says where it stands.
  static let standing = LightRule(gone: -0.62, across: 1, air: 1)

  init(gone: Double, across: Double, air: Double) {
    (self.gone, self.across, self.air) = (gone, across, air)
  }

  public init(now: Date, span: Span) {
    let day = 24.0 * 60
    var since = now.timeIntervalSince(span.unlock) / 60
    var left = span.lock.timeIntervalSince(now) / 60
    if left <= 0, since < 0 {
      self.init(gone: 1, across: 1, air: 0)
      return
    }
    if since >= 0, since < Tuning.riseMinutes {
      self.init(
        gone: since.along(Tuning.rises), across: 0, air: (since / Tuning.firstMinutes).clamped())
      first = 1 - (since / Tuning.firstMinutes).clamped()
      return
    }
    // The next lock and the last unlock are a day from the ones it was told of.
    if since >= 0 { left += day } else { since += day }
    let highest = Tuning.sets[0].0
    let arrives = left + since - highest
    let leaves = min(Tuning.crossesFrom, arrives - 60)
    let across = ((since - leaves) / (arrives - leaves)).clamped()
    let byDay = Tuning.rises.last?.1 ?? 0
    self.init(
      gone: left < highest
        ? left.along(Tuning.sets) : byDay + (Tuning.sets[0].1 - byDay) * across,
      across: across, air: 1)
    last = (1 - left / Tuning.lastColorMinutes).clamped()
  }
}

extension Double {
  /// Read off a table of pairs in either order, straight between them.
  func along(_ table: [(Double, Double)]) -> Double {
    let rows = table.sorted { $0.0 < $1.0 }
    guard let next = rows.firstIndex(where: { $0.0 >= self }) else { return rows.last?.1 ?? 0 }
    guard next > 0 else { return rows[0].1 }
    let (a, b) = (rows[next - 1], rows[next])
    return a.1 + (b.1 - a.1) * (self - a.0) / (b.0 - a.0)
  }
}
