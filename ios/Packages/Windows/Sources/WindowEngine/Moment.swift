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

  init(now: Date, span: Span?, sky: SkyPlace) {
    locked = span?.contains(now) ?? false
    if locked {
      weights = [.lock: 1]
      (last, sunk) = (0, 1)
      return
    }
    let left = span.map { $0.lock.timeIntervalSince(now) / 60 }.flatMap { $0 > 0 ? $0 : nil }
    last = left.map { (1 - $0 / Tuning.lastMinutes).clamped() } ?? 0
    sunk = left.map { pow((1 - $0 / Tuning.descentMinutes).clamped(), Tuning.descentCurve) } ?? 0

    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: sky.timeZone) ?? .gmt
    let parts = calendar.dateComponents([.hour, .minute, .second], from: now)
    let minute =
      Double((parts.hour ?? 12) * 60 + (parts.minute ?? 0)) + Double(parts.second ?? 0) / 60

    let sun = Sky.sunAltitude(latitude: sky.latitude, longitude: sky.longitude, date: now)
    // Evening follows the real sunset, so it moves with the season and the place.
    let evening =
      sun.ramp(from: Tuning.eveningSunHigh, to: Tuning.eveningSunLow)
      * minute.ramp(from: 11 * 60, to: 13 * 60)

    let approaching = left.map { $0 < Tuning.approachingMinutes } ?? false
    let night: Time = approaching ? .eve : .late
    var base: [Time: Double]
    if minute < Tuning.dawnFrom {
      base = [night: 1]
    } else if minute < Tuning.dayFrom {
      let t = minute.ramp(from: Tuning.dawnFrom, to: Tuning.dawnFull)
      base = [night: 1 - t, .dawn: t]
    } else {
      let t = minute.ramp(from: Tuning.dayFrom, to: Tuning.dayFull)
      base = [.dawn: 1 - t, .day: t * (1 - evening), .eve: t * evening]
    }

    let late: Double
    if let left {
      late = left.ramp(from: Tuning.lateFrom, to: Tuning.lateTo)
    } else {
      late = minute.ramp(from: Tuning.lateByClockFrom, to: Tuning.lateByClockTo)
    }
    base = base.mapValues { $0 * (1 - late) }
    base[.late, default: 0] += late
    // In the last minutes the late colors go most of the way to the locked ones.
    let shift = Tuning.lastShift * last * (base[.late] ?? 0)
    base[.late, default: 0] -= shift
    base[.lock, default: 0] += shift
    weights = base
  }
}
