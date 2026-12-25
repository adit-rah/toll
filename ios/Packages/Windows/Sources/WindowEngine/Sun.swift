import Foundation

/// Where the sun and the stars stand. No network and no location permission: the place is a city.
enum Sky {
  static func julianDay(_ date: Date) -> Double { date.timeIntervalSince1970 / 86400 + 2_440_587.5 }

  static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }
  static func degrees(_ radians: Double) -> Double { radians * 180 / .pi }

  /// Hours, 0 to 24, for the meridian at this longitude.
  static func siderealHours(_ day: Double, longitude: Double) -> Double {
    (18.697374558 + 24.06570982441908 * (day - 2_451_545.0) + longitude / 15).wrapped(24)
  }

  /// Height above the horizon, and the way round from north through east, both in degrees.
  static func altitudeAzimuth(
    rightAscension: Double, declination: Double, latitude: Double, longitude: Double, day: Double
  ) -> (altitude: Double, azimuth: Double) {
    let h = radians((siderealHours(day, longitude: longitude) - rightAscension) * 15)
    let d = radians(declination)
    let l = radians(latitude)
    let a = asin((sin(d) * sin(l) + cos(d) * cos(l) * cos(h)).clamped(-1, 1))
    let z = atan2(sin(h), cos(h) * sin(l) - tan(d) * cos(l))
    return (degrees(a), (degrees(z) + 180).wrapped(360))
  }

  /// Right ascension in hours and declination in degrees of a point given along the ecliptic.
  static func equatorial(longitude: Double, latitude: Double) -> (Double, Double) {
    let e = radians(23.439)
    let a = radians(longitude)
    let b = radians(latitude)
    let ra = degrees(atan2(sin(a) * cos(e) - tan(b) * sin(e), cos(a))) / 15
    let dec = degrees(asin((sin(b) * cos(e) + cos(b) * sin(e) * sin(a)).clamped(-1, 1)))
    return (ra.wrapped(24), dec)
  }

  /// The sun, good to a few hundredths of a degree.
  static func sun(day: Double) -> (rightAscension: Double, declination: Double, longitude: Double) {
    let d = day - 2_451_545.0
    let anomaly = radians(357.529 + 0.985_600_28 * d)
    let longitude = 280.459 + 0.985_647_36 * d + 1.915 * sin(anomaly) + 0.020 * sin(2 * anomaly)
    let (ra, dec) = equatorial(longitude: longitude, latitude: 0)
    return (ra, dec, longitude)
  }

  static func sunAltitude(latitude: Double, longitude: Double, date: Date) -> Double {
    let day = julianDay(date)
    let s = sun(day: day)
    return altitudeAzimuth(
      rightAscension: s.rightAscension, declination: s.declination, latitude: latitude,
      longitude: longitude, day: day
    ).altitude
  }
}
