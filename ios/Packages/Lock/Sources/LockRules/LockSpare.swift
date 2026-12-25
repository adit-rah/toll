import Foundation
import Promises

/// The one thing a wake needs when it can't read the rest: until when apps are locked.
public struct LockSpare: Codable, Equatable, Sendable {
  public var until: Date?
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
