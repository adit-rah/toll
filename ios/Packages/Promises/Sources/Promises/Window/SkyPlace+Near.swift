import Foundation

extension SkyPlace {
  /// The sky of the big city nearest to here. Where they are is used for this and not kept: the city's
  /// own place is what's saved. `zone` is the one the phone keeps time in.
  public static func nearest(latitude: Double, longitude: Double, zone: TimeZone) -> SkyPlace? {
    let stretch = cos(latitude * .pi / 180)
    func far(_ city: (latitude: Double, longitude: Double)) -> Double {
      let east = remainder(city.longitude - longitude, 360) * stretch
      return (city.latitude - latitude) * (city.latitude - latitude) + east * east
    }
    let best = cities.min { (far($0.value), $0.key) < (far($1.value), $1.key) }
    guard let best, let found = TimeZone(identifier: best.key) else { return nil }
    let city = SkyPlace(of: found)
    return SkyPlace(
      city: city.city, latitude: city.latitude, longitude: city.longitude,
      timeZone: zone.identifier, snowyWinters: city.snowyWinters, corrected: true)
  }
}
