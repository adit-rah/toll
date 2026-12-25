import Foundation

/// The moon as it is at one moment, seen from one place. Good to about a degree.
public struct Moon: Sendable {
  /// Degrees round its month: 0 new, 180 full.
  public let age: Double
  /// How much of the face is lit, 0 to 1.
  public let lit: Double
  /// Degrees above the horizon, as seen from the ground.
  public let altitude: Double
  public let azimuth: Double
  /// Which way the lit side faces, in degrees anticlockwise from straight up.
  public let tilt: Double

  public init(at date: Date, latitude: Double, longitude: Double) {
    let day = Sky.julianDay(date)
    let d = day - 2_451_545.0
    let s = { (v: Double) in sin(Sky.radians(v)) }
    let mean = 218.316 + 13.176396 * d
    let anomaly = 134.963 + 13.064993 * d
    let node = 93.272 + 13.229350 * d
    let apart = 297.850 + 12.190749 * d
    let sunAnomaly = 357.529 + 0.985_600_28 * d
    let along =
      mean + 6.289 * s(anomaly) + 1.274 * s(2 * apart - anomaly) + 0.658 * s(2 * apart)
      + 0.214 * s(2 * anomaly) - 0.186 * s(sunAnomaly) - 0.114 * s(2 * node)
    let across =
      5.128 * s(node) + 0.281 * s(anomaly + node) + 0.278 * s(anomaly - node)
      + 0.173 * s(2 * apart - node)
    let sun = Sky.sun(day: day)
    let (ra, dec) = Sky.equatorial(longitude: along, latitude: across)
    let seen = Sky.altitudeAzimuth(
      rightAscension: ra, declination: dec, latitude: latitude, longitude: longitude, day: day)

    age = (along - sun.longitude).wrapped(360)
    let elongation = cos(Sky.radians(across)) * cos(Sky.radians(age))
    lit = (1 - elongation) / 2
    // Seen from the ground and not from the middle of the Earth, the moon sits up to a degree lower.
    altitude = seen.altitude - 0.95 * cos(Sky.radians(seen.altitude))
    azimuth = seen.azimuth

    let (d1, d0) = (Sky.radians(dec), Sky.radians(sun.declination))
    let turn = Sky.radians((sun.rightAscension - ra) * 15)
    let limb = atan2(cos(d0) * sin(turn), sin(d0) * cos(d1) - cos(d0) * sin(d1) * cos(turn))
    let hour = Sky.radians((Sky.siderealHours(day, longitude: longitude) - ra) * 15)
    let l = Sky.radians(latitude)
    let parallactic = atan2(sin(hour), tan(l) * cos(d1) - sin(d1) * cos(hour))
    tilt = Sky.degrees(limb - parallactic).wrapped(360)
  }
}
