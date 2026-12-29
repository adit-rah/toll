import Foundation

/// The few things done to the lock's folder, so a test can lose a file, keep it shut or break it.
public protocol LockDisk {
  func look(at name: String) -> OnDisk
  /// The whole new file or none of it.
  func put(_ data: Data, at name: String) -> Bool
  func remove(_ name: String)
  /// Takes the other's place. It needn't be readable. False when it's still where it was.
  func move(_ name: String, to other: String) -> Bool
  /// The lock before this one left its file.
  func hasEarlierLock() -> Bool
  /// Another one after every change to the file.
  func stamp(of name: String) -> Stamp
}

public enum Stamp: Equatable, Sendable {
  case none
  case file([Int])
  case content(OnDisk)
}

extension LockDisk {
  public func stamp(of name: String) -> Stamp { .content(look(at: name)) }
}

public enum OnDisk: Equatable, Sendable {
  case nothing
  case data(Data)
  /// It's there and can't be opened now, such as before the phone is first unlocked.
  case shut
}
