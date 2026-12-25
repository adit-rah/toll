import Foundation
import Promises

/// The five times a window has colors for.
enum Time: String, CaseIterable {
  case eve, late, lock, day, dawn
}

/// What the clock says about the picture: which colors, how far the light has sunk, and whether the
/// last minutes have begun.
struct Moment {
  /// How much of each time's colors, adding up to 1.
  var weights: [Time: Double]
  var locked: Bool
  /// 0 until the last 10 minutes, then up to 1 at the lock.
  var last: Double
  /// 0 with the light high, 1 with it gone.
  var sunk: Double

  subscript(_ time: Time) -> Double { weights[time] ?? 0 }
  var daylight: Double { self[.dawn] + self[.day] }

  init(_ time: Time, sunk: Double = 0.2) {
    weights = [time: 1]
    locked = time == .lock
    last = 0
    self.sunk = sunk
  }

  /// Every weight here changes a little at a time, whoever's lock it is and whatever the hour. The
  /// one exception is the lock itself, which is eased over the minutes after it.
  init(now: Date, span: Span?, sky: SkyPlace) {
    locked = span?.contains(now) ?? false
    if let span, locked {
      let t = (now.timeIntervalSince(span.lock) / 60).ramp(from: 0, to: Tuning.settleMinutes)
      // It starts from where the last minutes left the sky.
      let before = Moment.open(now: span.lock, left: 0, sky: sky)
      weights = before.mapValues { $0 * (1 - Tuning.lastShift) * (1 - t) }
      weights[.lock] = 1 - weights.values.reduce(0, +)
      (last, sunk) = (0, 1)
      return
    }
    let left = span.map { $0.lock.timeIntervalSince(now) / 60 }.flatMap { $0 > 0 ? $0 : nil }
    last = left.map { (1 - $0 / Tuning.lastMinutes).clamped() } ?? 0
    sunk = left.map { pow((1 - $0 / Tuning.descentMinutes).clamped(), Tuning.descentCurve) } ?? 0
    weights = Moment.open(now: now, left: left, sky: sky)
    // In the last minutes the late colors go most of the way to the locked ones.
    let shift = Tuning.lastShift * last * (weights[.late] ?? 0)
    weights[.late, default: 0] -= shift
    weights[.lock, default: 0] += shift

    // The morning comes out of the night's colors.
    if let span, now >= span.unlock {
      let t = (now.timeIntervalSince(span.unlock) / 60).ramp(from: 0, to: Tuning.wakeMinutes)
      weights = weights.mapValues { $0 * t }
      weights[.lock, default: 0] += 1 - t
    }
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
    let byLock = left.map { $0.ramp(from: Tuning.lateFrom, to: Tuning.lateTo) } ?? 0
    // Whichever is later. A lock that's far off never turns a night back into an evening.
    let late = max(byClock, byLock)
    base = base.mapValues { $0 * (1 - late) }
    base[.late, default: 0] += late
    return base
  }
}
