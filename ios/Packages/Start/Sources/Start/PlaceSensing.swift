import Foundation
import Promises

/// iPhone, asked where they are. Nothing here is kept or written down.
public protocol PlaceSensing: Sendable {
  func access() async -> PlaceAccess
  /// iPhone's question. `always` also asks to check while the app is closed.
  func ask(always: Bool) async -> PlaceAccess
  /// Nil when iPhone can't tell closely enough. `roughly` is good enough for the sky.
  func here(roughly: Bool) async -> (latitude: Double, longitude: Double)?
  /// Watches this one place, or none.
  func watch(_ place: SavedPlace?) async
  /// Whether they're inside the watched place. Nil while iPhone hasn't said.
  func isInside() async -> Bool?
  func newID() -> UUID
}
