import Foundation

/// One block (D29): these apps, at this place, in these hours, with its own pauses (D136). Exactly
/// one is the Sleep block, whose occurrences are the nights the trial counts.
public struct Block: Codable, Hashable, Sendable, Identifiable {
  public enum Kind: String, Codable, CaseIterable, Sendable {
    case sleep, study, work, gym, other
  }

  public var id: BlockID
  public var name: String
  public var kind: Kind
  /// Nil: anywhere.
  public var place: PlaceID?
  public var schedule: WeeklySchedule
  /// The encoded `FamilyActivitySelection`; opaque here, read only by the Screen Time adapter.
  public var apps: Data?
  /// Apps and sites named one by one in `apps`, counted when it was chosen: iOS limits the block to 50
  /// by name across every block (D29), and the domain cannot open `apps` to count them.
  public var appCount: Int
  public var categoryCount: Int
  /// Apps kept open inside the block's categories (D140): a ride or messaging app under Social
  /// stays usable while the rest of the category is locked. The encoded `FamilyActivitySelection`,
  /// opaque here like `apps`; only its apps and sites matter, and only while a category is chosen.
  public var keptOpen: Data?
  /// The apps and sites in `keptOpen`, counted when chosen. Apart from `appCount`: iOS's limit is
  /// on what's shielded by name, and these are the category's exceptions.
  public var keptOpenCount: Int
  public var isOn: Bool
  /// Without Always location the app can't tell when the user is at `place`. True: the block waits
  /// for Always instead of running on its hours anywhere (D37). The user chooses when saving (#63).
  /// Sleep ignores it: Sleep always runs on its hours (D37).
  public var onlyAtPlace: Bool
  /// Its own pauses (D136), the night's included.
  public var pauses: Pauses

  public init(
    id: BlockID = .make(), name: String, kind: Kind, place: PlaceID?, schedule: WeeklySchedule,
    apps: Data?, appCount: Int = 0, categoryCount: Int = 0, keptOpen: Data? = nil,
    keptOpenCount: Int = 0, isOn: Bool = true, onlyAtPlace: Bool = false,
    pauses: Pauses = Pauses()
  ) {
    self.id = id
    self.name = name
    self.kind = kind
    self.place = place
    self.schedule = schedule
    self.apps = apps
    self.appCount = appCount
    self.categoryCount = categoryCount
    self.keptOpen = keptOpen
    self.keptOpenCount = keptOpenCount
    self.isOn = isOn
    self.onlyAtPlace = onlyAtPlace
    self.pauses = pauses
  }

  public var isSleep: Bool { kind == .sleep }

  /// What the shield keeps open: only inside a category, so nothing without one (D140).
  public var keepsOpen: Data? { categoryCount > 0 && keptOpenCount > 0 ? keptOpen : nil }

  /// The blocks that may hold an app known only by its category: iOS hands the block screen's
  /// button a category-shielded app's category alone, never the app (D140). A block that keeps
  /// apps open inside its categories may be keeping this one, so one that keeps none is surely
  /// the one whose shield is up, and the screen named it; with none such, all of them.
  public static func holdingCategory(_ naming: [Block]) -> [Block] {
    let whole = naming.filter { $0.keepsOpen == nil }
    return whole.isEmpty ? naming : whole
  }
}

/// A place blocks share by id, so moving Home moves every block at Home.
public struct Place: Codable, Hashable, Sendable, Identifiable {
  public var id: PlaceID
  public var name: String
  public var latitude: Double
  public var longitude: Double
  public var radiusMeters: Double

  public init(
    id: PlaceID = .make(), name: String, latitude: Double, longitude: Double, radiusMeters: Double
  ) {
    self.id = id
    self.name = name
    self.latitude = latitude
    self.longitude = longitude
    self.radiusMeters = radiusMeters
  }

  /// Same spot and size; the name does not move the region.
  public func sameRegion(as other: Place) -> Bool {
    latitude == other.latitude && longitude == other.longitude && radiusMeters == other.radiusMeters
  }
}

/// The last word from region monitoring for one place: one boolean and when it came (spec §9).
public struct Presence: Codable, Hashable, Sendable {
  public var isInside: Bool
  public var at: Date

  public init(isInside: Bool, at: Date) {
    self.isInside = isInside
    self.at = at
  }
}

/// Decisions D8, D37: without Always and Precise location, places are ignored and every block runs on
/// its hours alone, so nothing paid depends on location.
public enum LocationMode: String, Codable, Hashable, Sendable {
  case places
  case scheduleOnly
}
