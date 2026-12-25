import Foundation

extension LockPart {
  /// For a lock that can't say yet. It answers as a lock that can't be read does, so nothing is
  /// offered or promised from it. It goes once every lock says it itself.
  public func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    .refused(.readOnly, status(at: now))
  }
}
