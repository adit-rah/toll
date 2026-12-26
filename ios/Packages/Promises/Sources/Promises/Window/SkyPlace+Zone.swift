import Foundation

extension SkyPlace {
  /// The sky of the main city of a time zone: close enough for where the sun and the moon stand, and
  /// it asks for nothing. A zone with no city goes by its hours from Greenwich.
  public init(of zone: TimeZone) {
    let name = zone.identifier
    let found = Self.cities[name]
    let latitude = found?.latitude ?? Self.middleLatitude
    let city = found == nil ? "" : name.split(separator: "/").last.map(String.init) ?? ""
    self.init(
      city: city.replacingOccurrences(of: "_", with: " "), latitude: latitude,
      longitude: found?.longitude ?? Double(zone.secondsFromGMT()) / 3600 * 15, timeZone: name,
      snowyWinters: found != nil && Self.isSnowy(name, latitude: latitude))
  }

  /// Far enough from the equator that snow falls most winters, but for the mild coasts.
  private static func isSnowy(_ zone: String, latitude: Double) -> Bool {
    if mild.contains(zone) { return false }
    return abs(latitude) >= snowLatitude || snowyAnyway.contains(zone)
  }

  private static let middleLatitude = 45.0
  private static let snowLatitude = 40.0
  private static let snowyAnyway: Set<String> = [
    "America/Denver", "Asia/Seoul", "Asia/Kabul",
  ]
  private static let mild: Set<String> = [
    "America/Vancouver", "Atlantic/Azores", "Atlantic/Faroe", "Atlantic/Faeroe", "Europe/Amsterdam",
    "Europe/Brussels", "Europe/Dublin", "Europe/Guernsey", "Europe/Isle_of_Man", "Europe/Jersey",
    "Europe/Lisbon", "Europe/London", "Europe/Paris", "Pacific/Auckland",
  ]

  private static let cities: [String: (latitude: Double, longitude: Double)] = Dictionary(
    ZoneCities.table.split(separator: ";").compactMap { entry in
      let words = entry.split(separator: " ")
      guard words.count == 3, let latitude = Double(words[1]), let longitude = Double(words[2])
      else { return nil }
      return (String(words[0]), (latitude, longitude))
    }, uniquingKeysWith: { first, _ in first })
}
