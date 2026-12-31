import Foundation
import Promises

/// The five times a window has colors for.
public enum Time: String, CaseIterable, Sendable {
  case eve, late, lock, day, dawn
}

/// What the clock says about the picture: which colors, where the light is, and whether the last
/// minutes have begun.
struct Moment {
  /// How much of each time's colors, adding up to 1.
  var weights: [Time: Double]
  var locked: Bool
  /// 0 until the last 10 minutes, then up to 1 at the lock.
  var last: Double
  var light: LightRule

  subscript(_ time: Time) -> Double { weights[time] ?? 0 }
  var daylight: Double { self[.dawn] + self[.day] }

  /// Some way through an evening, whatever the time is, from 0 to 1.
  init(evening: Double) {
    self.init(.eve)
    weights = [.eve: 1 - evening.clamped(), .late: evening.clamped()]
  }

  init(_ time: Time) {
    weights = [time: 1]
    locked = time == .lock
    last = 0
    light = .standing
    if locked { (light.gone, light.air) = (1, 0) }
  }

  /// Every weight here changes a little at a time, but for the lock and the unlock: the window plays
  /// those as they happen.
  init(now: Date, span: Span?, sky: SkyPlace) {
    locked = span?.contains(now) ?? false
    light = span.map { LightRule(now: now, span: $0) } ?? .standing
    if locked {
      weights = [.lock: 1]
      last = 0
      return
    }
    let left = span.map { $0.lock.timeIntervalSince(now) / 60 }.flatMap { $0 > 0 ? $0 : nil }
    last = left.map { (1 - $0 / Tuning.lastMinutes).clamped() } ?? 0
    weights = Moment.open(now: now, left: left, sky: sky)
    // In the last minutes the late colors go some of the way to the locked ones.
    let near = left.map { (1 - $0 / Tuning.shiftMinutes).clamped() } ?? 0
    let shift = Tuning.lastShift * near * (weights[.late] ?? 0)
    weights[.late, default: 0] -= shift
    weights[.lock, default: 0] += shift
  }

  /// The colors of an hour with nothing locked: by the sun and the clock, turning late as a lock
  /// `left` minutes away comes near.
  private static func open(now: Date, left: Double?, sky: SkyPlace) -> [Time: Double] {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: sky.timeZone) ?? .gmt
    let parts = calendar.dateComponents([.hour, .minute, .second], from: now)
    let minute =
      Double((parts.hour ?? 12) * 60 + (parts.minute ?? 0)) + Double(parts.second ?? 0) / 60

    var base: [Time: Double]
    if minute < Tuning.dayFrom {
      let t = minute.ramp(from: Tuning.dawnFrom, to: Tuning.dawnFull)
      base = [.late: 1 - t, .dawn: t]
    } else {
      // Evening follows the real sunset, so it moves with the season and the place.
      let sun = Sky.sunAltitude(latitude: sky.latitude, longitude: sky.longitude, date: now)
      let evening =
        sun.ramp(from: Tuning.eveningSunHigh, to: Tuning.eveningSunLow)
        * minute.ramp(from: 11 * 60, to: 13 * 60)
      let t = minute.ramp(from: Tuning.dayFrom, to: Tuning.dayFull)
      base = [.dawn: 1 - t, .day: t * (1 - evening), .eve: t * evening]
    }

    let byClock =
      minute < 12 * 60 ? 0 : minute.ramp(from: Tuning.lateByClockFrom, to: Tuning.lateByClockTo)
    let byLock =
      left.map { (($0 - Tuning.lateFrom) / (Tuning.lateTo - Tuning.lateFrom)).clamped() } ?? 0
    // Whichever is later. A lock that's far off never turns a night back into an evening.
    let late = max(byClock, byLock)
    base = base.mapValues { $0 * (1 - late) }
    base[.late, default: 0] += late
    return base
  }
}
