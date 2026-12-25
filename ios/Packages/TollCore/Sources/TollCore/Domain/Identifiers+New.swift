import Foundation

// A new block or place gets an id here, not in the lock: its rules never roll dice.

extension BlockID {
  public static func make() -> BlockID { BlockID(UUID().uuidString.lowercased()) }
}

extension PlaceID {
  public static func make() -> PlaceID { PlaceID(UUID().uuidString.lowercased()) }
}

extension Block {
  public init(
    name: String, kind: Kind, place: PlaceID?, schedule: WeeklySchedule, apps: Data?,
    appCount: Int = 0, categoryCount: Int = 0, keptOpen: Data? = nil, keptOpenCount: Int = 0,
    isOn: Bool = true, onlyAtPlace: Bool = false, pauses: Pauses = Pauses()
  ) {
    self.init(
      id: .make(), name: name, kind: kind, place: place, schedule: schedule, apps: apps,
      appCount: appCount, categoryCount: categoryCount, keptOpen: keptOpen,
      keptOpenCount: keptOpenCount, isOn: isOn, onlyAtPlace: onlyAtPlace, pauses: pauses)
  }
}

extension Place {
  public init(name: String, latitude: Double, longitude: Double, radiusMeters: Double) {
    self.init(
      id: .make(), name: name, latitude: latitude, longitude: longitude,
      radiusMeters: radiusMeters)
  }
}
