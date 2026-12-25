import Foundation

public enum StoredCircle: Sendable, Equatable {
  case nothing
  case circle(Circle)
  /// It's there and can't be opened now, or a newer version wrote it: look again later, write nothing.
  case shut
  /// It can't be read and never will be. Whoever writes next keeps it aside.
  case broken
}

/// Where the one file is kept. Reading and writing it is an adapter's job.
public protocol CircleStore: Sendable {
  func read() -> StoredCircle
  /// False when it wasn't written.
  func write(_ circle: Circle) -> Bool
}
