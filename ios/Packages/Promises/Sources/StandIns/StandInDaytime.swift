import Foundation
import Promises

/// The two made-up people with a daytime lock at a place: one whose iPhone says where they are, and
/// one who never let it.
public struct StandInDaytime: Sendable {
  public let lock: DaytimeLock
  public let place: SavedPlace
  public let allowed: Bool

  public static func of(_ person: Person) -> StandInDaytime? {
    switch person.id {
    case People.losesTrack.id: example("Study", at: "The library", id: 1, allowed: true)
    case People.typedTimes.id: example("Work", at: "The office", id: 2, allowed: false)
    default: nil
    }
  }

  private static func example(
    _ name: String, at place: String, id: UInt8, allowed: Bool
  ) -> StandInDaytime {
    let spot = SavedPlace(
      id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, id)), name: place, latitude: 0,
      longitude: 0, meters: 100)
    let lock = DaytimeLock(
      id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, id)), name: name,
      weekdays: [2, 3, 4, 5, 6], from: TimeOfDay(9, 0), to: TimeOfDay(17, 0), place: spot.id)
    return StandInDaytime(lock: lock, place: spot, allowed: allowed)
  }
}
