import Foundation

/// One separate piece of upkeep, such as moving files to a new shape or clearing what's left over. The
/// app must work as well without it: iPhone may never leave time for it, and one that stopped the app
/// isn't run again.
public protocol Job: Sendable {
  /// For the note of what has run. Another job never gets the same one.
  var name: String { get }
  /// Does one small piece, well under a tenth of a second. It looks each time for what there still is to
  /// do and keeps no place of its own, so whatever stopped it, the next time goes on from there and
  /// does nothing twice.
  func next(at time: JobTime) -> Went
}

public enum Went: Sendable, Equatable {
  /// There may be another piece.
  case more
  case done
  /// It can't go on today, such as on a locked phone or a full disk.
  case notNow
}

public struct JobTime: Sendable, Equatable {
  public let now: Date
  /// When upkeep first ran on this iPhone, which is after the earlier app had handed over.
  public let first: Date

  public init(now: Date, first: Date) {
    self.now = now
    self.first = first
  }
}
