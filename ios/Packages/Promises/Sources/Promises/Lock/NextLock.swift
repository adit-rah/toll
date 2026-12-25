import Foundation

/// The next lock that isn't on yet, of any kind: when chosen apps will be shut for it, with pauses,
/// skips and an unlock that's running counted in. A lock that belongs to a place counts as coming,
/// because nobody knows where they'll be by then.
public struct NextLock: Codable, Sendable, Equatable {
  public let starts: Date
  public let ends: Date
  /// Which daytime lock it is. Nil is the night's.
  public let daytime: UUID?
  /// The daytime lock's name, or nothing for the night's.
  public let name: String

  public init(starts: Date, ends: Date, daytime: UUID? = nil, name: String = "") {
    self.starts = starts
    self.ends = ends
    self.daytime = daytime
    self.name = name
  }
}

extension LockAnswer {
  /// The same answer, whose status also says which lock is next.
  public func saying(next: NextLock?) -> LockAnswer {
    var status = status
    status.next = next
    return switch self {
    case .done: .done(status)
    case .fromMorning: .fromMorning(status)
    case .refused(let refusal, _): .refused(refusal, status)
    }
  }
}
