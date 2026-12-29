import Foundation
import Promises

/// What a wake needs when it can't read the rest: until when apps are locked.
public struct LockSpare: Codable, Equatable, Sendable {
  public var until: Date?
  /// A way out used while the book couldn't be read, when iPhone took no timer whose name says so. The
  /// same name. The next book that's written takes this file's place, and has it.
  public var wayOut: String?
  public init(until: Date?) { self.until = until }
}

extension LockBook {
  /// The file was lost, and with it which apps to lock and when. Someone is asked to choose again.
  package static var afterLoss: LockBook {
    var book = LockBook()
    book.appsVoid = true
    return book
  }
}

extension LockBook {
  /// The files put aside that have been kept long enough. One that couldn't be removed is one of them
  /// again at the next look.
  mutating func ageAsides(_ there: Set<Int>, at now: Date) -> [Int] {
    // A date still to come is from a clock that ran ahead.
    asides = Dictionary(
      uniqueKeysWithValues: there.map { ($0, min(asides[$0] ?? now, now)) })
    return there.filter { number in
      asides[number].map { now.timeIntervalSince($0) >= LockNumbers.asideLasts } ?? false
    }.sorted()
  }
}
