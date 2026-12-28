import Foundation
import Promises

/// What the lock is told about home, and what's watched.
///
/// "They're away" is believed only while iPhone can also say that they came back. Whenever it can't,
/// the lock hears "home", which is how it locks on any night. So taking the permission away never
/// keeps apps open.
public enum PlaceRules {
  public struct Told: Equatable, Sendable {
    public var watch: SavedPlace?
    /// Empty says nothing.
    public var seen: [UUID: Bool]
  }

  public static func tell(
    _ access: PlaceAccess, onlyAtHome: Bool, home: SavedPlace?, inside: Bool?
  ) -> Told {
    guard onlyAtHome, let home else { return Told(watch: nil, seen: [:]) }
    guard access == .always else { return Told(watch: nil, seen: [home.id: true]) }
    return Told(watch: home, seen: inside.map { [home.id: $0] } ?? [:])
  }
}
